import Foundation
import IoTByJove
import SBJStructure
import SBJLocalization

@SBJStructure
public struct LocationStatus: Codable, Equatable {
	static let observationNomenclature = SBJNomenclature(title: "Current RFID feedback", summary: "A currently reported tag at a connected reader. No inferred location or connection to the tagged equipment.")
	public var equipment: String = ""
	public var location: String = ""
	public var reader: String = ""
	public var count: Int = 0
	public var anotherRound: Bool = false

	public init() {}

	public init(equipment: String, observation: RFIDObservation) {
		self.equipment = equipment
		location = observation.location
		reader = String(observation.sample.rfid.reader)
		count = observation.sample.count
		anotherRound = observation.sample.anotherRound
	}
}

@SBJStructure
public struct SystemStatus: Codable, Equatable {
	public var scanning: Bool = false
	public var radio: String = ""
	public var devices: [DeviceStatus] = []
	public var readerSamples: [LocationStatus] = []
	public var stopTargets: [String] = []

	public init() {}

	private static let readerSamplesNomenclature = LocationStatus.observationNomenclature
	private static let devicesNomenclature = SBJNomenclature(title: "Discovered facilities", summary: "Includes disconnected and unselected devices.")
	private static let stopTargetsNomenclature = SBJNomenclature(title: "Authorized All Off targets")

}

/// Routing evidence stays outside the model-visible status.
public struct SystemReport: Equatable {
	public let sessionID: UUID
	public let status: SystemStatus
	fileprivate let reports: [DeviceReport]
	fileprivate let targets: [UUID]
}

/// Builds detached system reports and coordinates explicit stop requests.
@MainActor
public final class FacilitySystem {
	private let repository: FacilityRepository
	private let id = UUID()
	private let radio: @MainActor () -> String
	private let disclose: @MainActor (BLECharacteristicReading) -> Bool

	public init(
		repository: FacilityRepository,
		radio: @escaping @MainActor () -> String = { "" },
		disclose: @escaping @MainActor (BLECharacteristicReading) -> Bool = { _ in false }
	) {
		self.repository = repository
		self.radio = radio
		self.disclose = disclose
	}

	public func report(selected: FacilityEntry.ID? = nil) -> SystemReport {
		var status = SystemStatus()
		status.scanning = repository.scanning
		status.radio = radio()
		var reports: [DeviceReport] = []
		var targets: [UUID] = []
		let entries = repository.operationalEntries
		let presented = Set(repository.facilities.map(\.incarnation))
		let composed = repository.activeCompositionDependencies
		for entry in entries {
			let visible = presented.contains(entry.incarnation)
			guard visible || composed.contains(entry.incarnation) else { continue }
			let operation = (entry.facility as? any FacilityOperationalReporting)?.operationalStatus
			let token = operation?.sessionID ?? entry.incarnation
			var value = DeviceStatus()
			if let device = entry.facility.bleDevice {
				value = DeviceReport(
					device: device, sessionID: token,
					disclose: { visible && self.disclose($0) }
				).status
			} else if let custom = entry.facility as? any FacilityStatusProviding {
				value = custom.deviceStatus
			} else {
				value.name = entry.name
				value.service = entry.nomenclature.title
				value.connection = entry.connectionState.presentedValue
			}
			if visible, entry.connectionState == .connected, let observation = operation?.rfidObservation,
				observation.sample.hasContent {
				let record = repository.registry?.record(tag: observation.sample.rfid.id)
				let equipment = record.map { repository.displayName(for: $0) } ?? "Unassigned tag"
				status.readerSamples.append(.init(equipment: equipment, observation: observation))
			}
			value.setNames(entry.names)
			value.reportedName = entry.reportedName
			value.name = entry.name
			value.connection = entry.connectionState.presentedValue
			value.selected = selected == entry.id
			value.reference = String(entry.id.device.uuidString.prefix(6))
			if let operation {
				value.requestedOutputs = operation.outputs
				if let battery = operation.battery { value.battery = battery }
			}
			if (entry.isActive || composed.contains(entry.incarnation)),
				operation?.canStop == true, entry.facility is any StoppableFacility,
				!value.requestedOutputs.isEmpty {
				targets.append(entry.incarnation)
				status.stopTargets.append("\(value.name) · \(value.reference)")
			}
			if visible { status.devices.append(value) }
			reports.append(DeviceReport(sessionID: token, revisions: operation?.revisions ?? [], status: value))
		}
		return SystemReport(sessionID: id, status: status, reports: reports, targets: targets)
	}

	/// Revalidate every route before issuing the first command. No suspension or retry.
	public func requestAllOff(matching expected: SystemReport, selected: FacilityEntry.ID? = nil) -> Bool {
		guard !expected.targets.isEmpty, report(selected: selected) == expected else { return false }
		let entries = repository.operationalEntries.filter { expected.targets.contains($0.incarnation) }
		guard entries.count == expected.targets.count else { return false }
		// Once dispatch begins, report an attempt even if a route disappears.
		for entry in entries { _ = entry.fullStop() }
		return true
	}
}
