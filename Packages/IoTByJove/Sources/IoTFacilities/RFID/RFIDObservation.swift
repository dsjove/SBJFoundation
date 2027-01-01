import Foundation
import IoTByJove

/// A currently reported tag at an operational reader. This is a derived
/// observation, never an identity, a history record, or document data.
public struct RFIDObservation: Equatable, Sendable {
	public let station: UUID
	public let location: String
	public let sample: SampledRFIDDetection

	public init(station: UUID, location: String, sample: SampledRFIDDetection) {
		self.station = station
		self.location = location
		self.sample = sample
	}
}

@MainActor
public extension FacilityEntry {
	/// A disconnected/removed entry cannot assert an RFID observation.
	var currentRFIDObservation: RFIDObservation? {
		guard !isRemoved, connectionState == .connected else { return nil }
		guard let observation = (facility as? any FacilityOperationalReporting)?.operationalStatus.rfidObservation,
			observation.sample.hasContent else { return nil }
		return observation
	}
}

@MainActor
public extension FacilityRepository {
	/// Project current feedback from presented facilities; no cache, history,
	/// inferred location, or independent expiration policy.
	var currentRFIDObservations: [RFIDObservation] {
		facilities.compactMap(\.currentRFIDObservation)
	}

	func currentRFIDObservations(for tag: Data) -> [RFIDObservation] {
		currentRFIDObservations.filter { $0.sample.rfid.id == tag }
	}
}
