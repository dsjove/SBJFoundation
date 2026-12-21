import Foundation
import IoTFacilities
import SBJLocalization
import SBJStructure

/// A detached, incarnation-scoped target for a host-approved management action.
@SBJStructure
public struct FacilityManagementStatus: Codable, Equatable {
	public var reference: String = ""
	public var name: String = ""
	public var connection: String = ""
	public var canConnect: Bool = false
	public var canDisconnect: Bool = false

	public init() {}

	public static let referenceNomenclature = SBJNomenclature(
		title: "Facility reference",
		summary: "Exact identifier for this appearance of a logical facility. Not a device name or RFID tag."
	)
}

/// The assistant's temporary document. None of its methods can act on hardware.
@SBJStructure
public struct IoTAssistantStatus: Codable, Equatable {
	public var system: SystemStatus = .init()
	public var facilities: [FacilityManagementStatus] = []
	public var canStartDiscovery: Bool = false
	public var canPauseDiscovery: Bool = false

	public init() {}

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		IoTAICommand(rawValue: method.sourceName) == nil ? .unspecified : .externalCommand
	}

	public func allOff() throws -> String { throw IoTAIError.requiresHost }
	public func startDiscovery() throws -> String { throw IoTAIError.requiresHost }
	public func pauseDiscovery() throws -> String { throw IoTAIError.requiresHost }
	public func connectFacility(reference: String) throws -> String { throw IoTAIError.requiresHost }
	public func disconnectFacility(reference: String) throws -> String { throw IoTAIError.requiresHost }

	public static let allOffNomenclature = SBJNomenclature(title: "All Off", summary: "Request zero on every listed stop target.")
	public static let startDiscoveryNomenclature = SBJNomenclature(title: "Start discovery", summary: "Request scanning when the host permits it.")
	public static let pauseDiscoveryNomenclature = SBJNomenclature(title: "Pause discovery", summary: "Pause scanning without disconnecting devices.")
	public static let connectFacilityNomenclature = SBJNomenclature(title: "Connect facility", summary: "Request connection for one eligible exact facility reference.")
	public static let disconnectFacilityNomenclature = SBJNomenclature(title: "Disconnect facility", summary: "Request host-managed shutdown and release of one eligible exact facility reference.")
}

enum IoTAIError: Error {
	case requiresHost
	case stale
}
