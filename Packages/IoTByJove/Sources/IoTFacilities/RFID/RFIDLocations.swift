import IoTVendors
import Foundation
import Observation
import IoTByJove
import SBJStructure
import SBJLocalization

/// One registry per tag namespace. A sighting establishes last location only.
@MainActor
@Observable
public final class RFIDLocations {
	@SBJStructure
	public struct Sighting: Codable, Equatable, Sendable {
		public let station: UUID
		public let location: String
		public let sample: SampledRFIDDetection

		public static var nomenclature: SBJNomenclature { LocationStatus.sightingNomenclature }

		public init(
			station: UUID,
			location: String,
			sample: SampledRFIDDetection
		) {
			self.station = station
			self.location = location
			self.sample = sample
		}
	}

	public enum Conflict: Error { case emptyTag, duplicateTag, duplicateDevice }

	public private(set) var assignments: [UUID: Data] = [:]
	public private(set) var names: [UUID: String] = [:]
	public private(set) var latest: Sighting?
	private var history: [Data: Sighting] = [:]

	public init() {}

	public func assign(
		tag: Data,
		to device: UUID,
		name: String? = nil
	) throws {
		guard tag.contains(where: { $0 != 0 }) else { throw Conflict.emptyTag }
		if assignments[device] == tag { return }
		guard assignments[device] == nil else { throw Conflict.duplicateDevice }
		guard !assignments.values.contains(tag) else { throw Conflict.duplicateTag }
		assignments[device] = tag
		names[device] = name
		if let latest, latest.sample.rfid.id == tag { history[tag] = latest }
	}

	public func unassign(_ device: UUID) {
		names[device] = nil
		if let tag = assignments.removeValue(forKey: device) {
			history[tag] = nil
			if latest?.sample.rfid.id == tag { latest = nil }
		}
	}

	public func lastSeen(_ device: UUID) -> Sighting? {
		guard let tag = assignments[device] else { return nil }
		return history[tag]
	}

	public func record(
		_ sample: SampledRFIDDetection,
		station: UUID,
		location: String
	) {
		let tag = sample.rfid.id
		guard tag.contains(where: { $0 != 0 }) else { return }
		let sighting = Sighting(station: station, location: location, sample: sample)
		if sample.date >= (latest?.sample.date ?? .distantPast) { latest = sighting }
		guard assignments.values.contains(tag), sample.date >= (history[tag]?.sample.date ?? .distantPast) else { return }
		history[tag] = sighting
	}
}
