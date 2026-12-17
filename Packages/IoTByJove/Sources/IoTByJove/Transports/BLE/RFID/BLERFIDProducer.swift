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
	private typealias Value = BLEProperty<IdentityTransformer<RFIDDetection>>

	private let noiseThresholdMS: Int
	private let silenceThresholdSecs: TimeInterval
	private var received: Value
	@ObservationIgnored private var staleTask: Task<Void, Never>?
	private var observation: ObserveToken?

	public private(set) var currentRFID: SampledRFIDDetection?

	public init(
		device: any BLECharacteristicAccess,
		component: DeviceComponent = EmptyComponent(),
		category: DeviceCategory = EmptyCategory(),
		subCategory: DeviceSubcategory = EmptySubCategory(),
		noiseThresholdMS: Int = 3000,
		silenceThresholdSecs: TimeInterval = 180.0
	) {
		self.noiseThresholdMS = noiseThresholdMS
		self.silenceThresholdSecs = silenceThresholdSecs

		received = .init(
			broadcaster: device,
			characteristic: DeviceAddress(
				component: component,
				category: category,
				subCategory: subCategory,
				channel: PropertyChannel.feedback
			),
			transformer: .init(),
			defaultValue: RFIDDetection()
		)

		observation = observeValue(of: received, \.feedback, with: self) { _, value, producer in
			producer?.updateCurrent(for: value)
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
		} else if let current = currentRFID, current.rfid.id == detection.id {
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
		received.reset()
	}
}
