import Foundation
import IoTByJove
import IoTFacilities

/// Host-selected permissions for one current repository entry.
public struct FacilityManagementTarget: Equatable {
	public let id: FacilityEntry.ID
	public let status: FacilityManagementStatus

	@MainActor
	public init(
		entry: FacilityEntry,
		canConnect: Bool,
		canDisconnect: Bool
	) {
		id = entry.id
		var status = FacilityManagementStatus()
		status.reference = entry.incarnation.uuidString
		status.name = entry.name
		status.connection = entry.connectionState.presentedValue
		status.canConnect = canConnect && !entry.isRemoved
		status.canDisconnect = canDisconnect && !entry.isRemoved
		self.status = status
	}
}

/// Immutable evidence for review and revalidation. The system report retains
/// hidden routing and feedback revisions; management references are per incarnation.
public struct IoTAISnapshot: Equatable {
	public let report: SystemReport
	public let facilities: [FacilityManagementTarget]
	public let canStartDiscovery: Bool
	public let canPauseDiscovery: Bool

	public init(
		report: SystemReport,
		facilities: [FacilityManagementTarget],
		canStartDiscovery: Bool,
		canPauseDiscovery: Bool
	) {
		self.report = report
		self.facilities = facilities
		self.canStartDiscovery = canStartDiscovery
		self.canPauseDiscovery = canPauseDiscovery
	}

	var status: IoTAssistantStatus {
		var status = IoTAssistantStatus()
		status.system = report.status
		status.facilities = facilities.map(\.status)
		status.canStartDiscovery = canStartDiscovery
		status.canPauseDiscovery = canPauseDiscovery
		return status
	}
}

/// Dispatch always belongs to the application, including stop-before-disconnect.
public enum IoTAIFacilityAction: Equatable {
	case allOff
	case setScanning(Bool)
	case connect(FacilityEntry.ID)
	case disconnect(FacilityEntry.ID)
}

enum IoTAICommand: String {
	case allOff, startDiscovery, pauseDiscovery, connectFacility, disconnectFacility
}

struct ResolvedFacilityAction: Equatable {
	let action: IoTAIFacilityAction
	let destinationID: String
	let title: String
}

extension IoTAISnapshot {
	/// Resolve only exact references from this snapshot and require explicit host permission.
	func resolve(_ command: IoTAICommand, arguments: Data) throws -> ResolvedFacilityAction {
		let values = try JSONDecoder().decode([String].self, from: arguments)
		switch command {
		case .allOff:
			guard values.isEmpty, !report.status.stopTargets.isEmpty else { throw IoTAIError.stale }
			return .init(
				action: .allOff,
				destinationID: report.sessionID.uuidString,
				title: report.status.stopTargets.joined(separator: ", ")
			)
		case .startDiscovery, .pauseDiscovery:
			let start = command == .startDiscovery
			guard values.isEmpty, start ? canStartDiscovery : canPauseDiscovery else { throw IoTAIError.stale }
			return .init(
				action: .setScanning(start),
				destinationID: report.sessionID.uuidString,
				title: start ? "Start discovery" : "Pause discovery"
			)
		case .connectFacility, .disconnectFacility:
			guard values.count == 1, let reference = values.first else { throw IoTAIError.stale }
			let matches = facilities.filter { $0.status.reference == reference }
			guard matches.count == 1, let target = matches.first else { throw IoTAIError.stale }
			let connect = command == .connectFacility
			guard connect ? target.status.canConnect : target.status.canDisconnect else { throw IoTAIError.stale }
			return .init(
				action: connect ? .connect(target.id) : .disconnect(target.id),
				destinationID: reference,
				title: (connect ? "Connect " : "Disconnect ") + target.status.name + " · " + reference
			)
		}
	}
}
