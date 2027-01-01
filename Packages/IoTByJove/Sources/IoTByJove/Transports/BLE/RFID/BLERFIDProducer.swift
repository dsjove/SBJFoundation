//
//  BLERFIDProducer.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/9/26.
//

import Foundation
import Observation
import SBJStructure
import SBJLocalization

/// Converts the known-working RFID reader's raw detections into sampled/current RFID state.
/// Preserve the existing reader timing semantics unless a hardware-backed change is intentional.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class BLERFIDProducer: RFIDProducing {
	public let noiseThresholdMS: Int
	public let silenceThresholdSecs: TimeInterval
	private var active = true
	@ObservationIgnored private var staleTask: Task<Void, Never>?
	@ObservationIgnored private var observation: DeviceSubscription?
	@ObservationIgnored private var consumers: [UUID: @MainActor (SampledRFIDDetection) -> Void] = [:]

	/// Deliver each sample synchronously, including repeated sightings.
	public func subscribe(_ consumer: any RFIDConsumer) -> UUID {
		subscribe { [weak consumer] in consumer?.consumeRFID($0) }
	}

	/// Register a closure for the lifetime of this reader or until unsubscribed.
	public func subscribe(_ receive: @escaping @MainActor (SampledRFIDDetection) -> Void) -> UUID {
		let key = UUID()
		if active { consumers[key] = receive }
		return key
	}

	public func unsubscribe(_ key: UUID) {
		consumers[key] = nil
	}

	public private(set) var currentRFID: SampledRFIDDetection?

	/// An active reader with no valid tag has no observed tag content.
	public var hasContent: Bool { currentRFID?.hasContent ?? false }

	private static let currentRFIDNomenclature = SBJNomenclature(title: "Current RFID sample", summary: "Latest sample, cleared by empty reader feedback, an optional host silence deadline, or reset.")
	private static let noiseThresholdMSNomenclature = SBJNomenclature(title: "Repeat threshold", summary: "Reader milliseconds between distinct sightings; negative values behave as zero.")
	private static let silenceThresholdSecsNomenclature = SBJNomenclature(title: "Host silence threshold", summary: "Fallback seconds before clearing the sample locally; nonpositive or nonfinite values disable host expiration when the reader manages its own clock.")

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
			peripheral.registerCharacteristicNomenclature(RFIDDetection.nomenclature, for: address)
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
		guard active else { return }
		if !detection.hasContent {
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
			for callback in Array(consumers.values) {
				guard active else { break }
				callback(sample)
			}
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

	/// Permanently retire this reader generation and cancel its transport route.
	/// Unlike resetRFID, this also rejects future samples.
	@SBJExclude
	public func invalidate() {
		guard active else { return }
		active = false
		consumers.removeAll()
		observation?.cancel()
		observation = nil
		resetRFID()
	}

	public func resetRFID() {
		currentRFID = nil
		staleTask?.cancel()
		staleTask = nil
	}
}
