import Foundation
import IoTByJove
import SBJStructure
import SBJLocalization

@SBJStructure
public struct LocationStatus: Codable, Equatable {
	public static let sightingNomenclature = SBJNomenclature(title: "Last RFID sighting", summary: "Historical evidence from a reader. Power and current location are unknown.")
	public var equipment: String = ""
	public var location: String = ""
	public var reader: String = ""
	public var received: String = ""
	public var readerMilliseconds: String = ""
	public var count: Int = 0
	public var anotherRound: Bool = false

	public init() {}

	public init(equipment: String, sighting: RFIDLocations.Sighting) {
		self.equipment = equipment
		location = sighting.location
		reader = String(sighting.sample.rfid.reader)
		received = sighting.sample.date.ISO8601Format()
		readerMilliseconds = String(sighting.sample.rfid.timestampMS)
		count = sighting.sample.count
		anotherRound = sighting.sample.anotherRound
	}
}

@SBJStructure
public struct SystemStatus: Codable, Equatable {
	public var scanning: Bool = false
	public var radio: String = ""
	public var devices: [DeviceStatus] = []
	public var sightings: [LocationStatus] = []
	public var readerSamples: [LocationStatus] = []
	public var stopTargets: [String] = []

	public init() {}

	public static func propertyNomenclature<Value>(for keyPath: KeyPath<SystemStatus, Value>) -> SBJNomenclature? {
		if keyPath == \SystemStatus.sightings { return LocationStatus.sightingNomenclature }
		if keyPath == \SystemStatus.devices { return .init(title: "Discovered facilities", summary: "Includes disconnected and unselected devices.") }
		if keyPath == \SystemStatus.stopTargets { return .init(title: "Authorized All Off targets") }
		return SBJNomenclatureResolver.resolve(_nomenclature(for: keyPath), for: Value.self)
	}

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		method.sourceName == "allOff" ? .externalCommand : .unspecified
	}

	public func allOff() throws -> String {
		throw NSError(domain: "IoT.RequiresReviewedHost", code: 1)
	}

	public static let allOffNomenclature: SBJNomenclature = .init(title: "All Off", summary: "Request zero on every available configured output in the system.")
}

/// Routing evidence stays outside the model-visible status.
public struct SystemReport: Equatable {
	public let sessionID: UUID
	public let status: SystemStatus
	fileprivate let reports: [DeviceReport]
	fileprivate let targets: [UUID]
}

/// Supply additional read-only data for a custom facility. Never perform I/O here.
@MainActor
public protocol FacilityStatusProviding: Facility {
	var deviceStatus: DeviceStatus { get }
}

/// A single root for the browser, assistant and other read-only consumers.
@MainActor
public final class FacilitySystem {
	public let repository: FacilityRepository
	public let locations: RFIDLocations
	private let id = UUID()
	private let radio: @MainActor () -> String
	private let disclose: @MainActor (BLECharacteristicReading) -> Bool

	public init(
		repository: FacilityRepository,
		locations: RFIDLocations = RFIDLocations(),
		radio: @escaping @MainActor () -> String = { "" },
		disclose: @escaping @MainActor (BLECharacteristicReading) -> Bool = { _ in false }
	) {
		self.repository = repository
		self.locations = locations
		self.radio = radio
		self.disclose = disclose
	}

	public func report(selected: FacilityEntry.ID? = nil) -> SystemReport {
		var status = SystemStatus()
		status.scanning = repository.scanning
		status.radio = radio()
		var reports: [DeviceReport] = []
		var targets: [UUID] = []
		let entries = repository.facilities
		for entry in entries {
			let cube = (entry.value as? CubeFacility)?.session
			let pf = entry.value as? PFFacility
			let direct = entry.value as? JoveBLEFacility
			var outputs = cube?.outputs.map { OutputStatus($0) } ?? pf?.outputs.map { OutputStatus($0) } ?? []
			var revisions = cube?.outputs.map(\.requestRevision) ?? pf?.outputs.map(\.requestRevision) ?? []
			if let direct {
				outputs = direct.outputs.map { channel in
					var output = OutputStatus(channel)
					switch channel.role {
					case .motor:
						output.idlePercent = direct.motor?.calibration.reported.map { Double($0) * 100 / 127 }
					case .lighting:
						output.lightCalibrationPercent = direct.lighting?.calibration.reported.map { Double($0) * 100 / 255 }
						output.sensedLightPercent = direct.lighting?.sensed.reported.map { Double($0) * 100 / 255 }
					}
					return output
				}
				revisions = direct.outputs.map(\.requestRevision) + [direct.calibrationRevision]
			}
			let token = cube?.sessionID ?? direct?.sessionID ?? entry.incarnation
			var value = DeviceStatus()
			if let custom = entry.value as? any FacilityStatusProviding {
				value = custom.deviceStatus
			} else if let facility = entry.value as? any BLEFacility {
				value = DeviceReport(
					device: facility.device, sessionID: token,
					disclose: { self.disclose($0) }
				).status
			} else {
				value.name = entry.name
				value.service = pf == nil ? entry.nomenclature.title : "Power Functions"
				value.connection = entry.connectionState.presentedValue
			}
			if let station = entry.value as? RFIDStation, station.device.connectionState == .connected,
				let sample = station.reader?.currentRFID {
				let assigned = locations.assignments.first { $0.value == sample.rfid.id }?.key
				let equipment = assigned.flatMap { locations.names[$0] } ?? "Unassigned tag"
				status.readerSamples.append(.init(
					equipment: equipment,
					sighting: .init(station: station.id, location: station.location, sample: sample)
				))
			}
			value.setNames(entry.names)
			value.connection = entry.connectionState.presentedValue
			value.selected = selected == entry.id
			value.reference = String(entry.id.device.uuidString.prefix(6))
			if cube != nil || pf != nil || direct != nil { value.requestedOutputs = outputs }
			if let review = cube?.review { value.battery = review.battery }
			let directAvailable = direct?.outputs.contains { $0.isAvailable } ?? false
			let eligible = cube?.available ?? (pf?.outputs.allSatisfy { $0.isAvailable } ?? directAvailable)
			if entry.isActive && eligible && !outputs.isEmpty {
				targets.append(entry.incarnation)
				status.stopTargets.append("\(value.name) · \(value.reference)")
			}
			status.devices.append(value)
			reports.append(DeviceReport(sessionID: token, revisions: revisions, status: value))
		}
		for device in locations.assignments.keys.sorted(by: { $0.uuidString < $1.uuidString }) {
			guard let seen = locations.lastSeen(device) else { continue }
			let name = entries.first { $0.id.device == device }?.name ?? locations.names[device] ?? "Device"
			status.sightings.append(LocationStatus(equipment: "\(name) · \(device.uuidString.prefix(6))", sighting: seen))
		}
		return SystemReport(sessionID: id, status: status, reports: reports, targets: targets)
	}

	/// Revalidate every route before issuing the first command. No suspension or retry.
	public func requestAllOff(matching expected: SystemReport, selected: FacilityEntry.ID? = nil) -> Bool {
		guard !expected.targets.isEmpty, report(selected: selected) == expected else { return false }
		let entries = repository.facilities.filter { expected.targets.contains($0.incarnation) }
		guard entries.count == expected.targets.count else { return false }
		// Once dispatch begins, report an attempt even if a route disappears.
		for entry in entries { _ = entry.fullStop() }
		return true
	}
}
