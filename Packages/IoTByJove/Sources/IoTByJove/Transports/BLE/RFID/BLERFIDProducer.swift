//
//  BLERFIDProducer.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/9/26.
//

import Foundation
import Observation
import SBJLocalization

/// Converts the known-working RFID reader's raw detections into sampled/current RFID state.
/// Preserve the existing reader timing semantics unless a hardware-backed change is intentional.
@MainActor
@Observable
public final class BLERFIDProducer: RFIDProducing {
	private let noiseThresholdMS: Int
	private let silenceThresholdSecs: TimeInterval
	@ObservationIgnored private var staleTask: Task<Void, Never>?
	@ObservationIgnored private var observation: DeviceSubscription?

	@ObservationIgnored private var consumers: [UUID: @MainActor (SampledRFIDDetection) -> Void] = [:]

	/// Deliver each sample synchronously, including repeated sightings.
	public func subscribe(_ consumer: any RFIDConsumer) -> UUID {
		let key = UUID()
		consumers[key] = { [weak consumer] in consumer?.consumeRFID($0) }
		return key
	}

	public func unsubscribe(_ key: UUID) {
		consumers[key] = nil
	}

	public private(set) var currentRFID: SampledRFIDDetection?

	public init(
		device: any BLECharacteristicAccess,
		component: DeviceComponent = EmptyComponent(),
		category: DeviceCategory = EmptyCategory(),
		subCategory: DeviceSubcategory = EmptySubCategory(),
		channel: DeviceChannel = PropertyChannel.feedback,
		noiseThresholdMS: Int = 3000,
		silenceThresholdSecs: TimeInterval = 180.0
	) {
		self.noiseThresholdMS = noiseThresholdMS
		self.silenceThresholdSecs = silenceThresholdSecs

		let address = DeviceAddress(
			component: component,
			category: category,
			subCategory: subCategory,
			channel: channel
		)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "RFID detection"), for: address)
		}
		if let data = device.cachedValue(for: address), let cached = try? RFIDDetection(unpack: data) {
			updateCurrent(for: cached)
		}
		// A sighting is an event. Equal consecutive payloads must both reach the sampler.
		observation = device.sink(id: UUID(), to: address) { [weak self] data in
			guard let detection = try? RFIDDetection(unpack: data) else { return }
			self?.updateCurrent(for: detection)
		}
	}

	isolated deinit {
		staleTask?.cancel()
		observation?.cancel()
	}

	public func receive(_ detection: RFIDDetection) {
		updateCurrent(for: detection)
	}

	private func updateCurrent(for detection: RFIDDetection) {
		if detection.id.isZero {
			currentRFID = nil
		} else if let current = currentRFID, current.rfid.id == detection.id, current.rfid.reader == detection.reader {
			// Reader timestamps are UInt32 milliseconds. Wrapping subtraction preserves elapsed
			// behavior if the embedded counter rolls over.
			let timeDiffMS = detection.timestampMS &- current.rfid.timestampMS
			let anotherRound = timeDiffMS > UInt32(clamping: noiseThresholdMS)
			currentRFID = .init(
				count: current.count + (anotherRound ? 1 : 0),
				anotherRound: anotherRound,
				rfid: detection
			)
		} else {
			currentRFID = .init(count: 1, anotherRound: true, rfid: detection)
		}

		startStaleCheck(currentRFID)
		if let sample = currentRFID {
			for callback in Array(consumers.values) { callback(sample) }
		}
	}

	private func startStaleCheck(_ detected: SampledRFIDDetection?) {
		staleTask?.cancel()
		staleTask = nil
		guard detected != nil, silenceThresholdSecs > 0, silenceThresholdSecs.isFinite else { return }
		let deadline = ContinuousClock.now.advanced(by: .seconds(silenceThresholdSecs))
		staleTask = Task { @MainActor [weak self] in
			do {
				try await Task.sleep(until: deadline, clock: .continuous)
			} catch {
				return
			}
			guard !Task.isCancelled, let self else { return }
			self.staleTask = nil
			self.currentRFID = nil
		}
	}

	public func resetRFID() {
		currentRFID = nil
		staleTask?.cancel()
		staleTask = nil
	}
}
