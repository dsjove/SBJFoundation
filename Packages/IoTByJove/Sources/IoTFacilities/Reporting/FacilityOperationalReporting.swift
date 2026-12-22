import Foundation

/// Supply additional read-only data for a custom facility. Never perform I/O here.
@MainActor
public protocol FacilityStatusProviding: Facility {
	var deviceStatus: DeviceStatus { get }
}

/// Cached, detached evidence from a facility that owns operating components.
/// Reporting never submits a request or reads a peripheral.
public struct FacilityOperationalStatus {
	public let sessionID: UUID?
	public let revisions: [UInt64]
	public let outputs: [OutputStatus]
	public let battery: String?
	public let canStop: Bool
	public let sighting: RFIDLocations.Sighting?

	public init(
		sessionID: UUID? = nil,
		revisions: [UInt64] = [],
		outputs: [OutputStatus] = [],
		battery: String? = nil,
		canStop: Bool = false,
		sighting: RFIDLocations.Sighting? = nil
	) {
		self.sessionID = sessionID
		self.revisions = revisions
		self.outputs = outputs
		self.battery = battery
		self.canStop = canStop
		self.sighting = sighting
	}
}

/// The facility, rather than the system or a consumer, knows which observations
/// and request revisions describe its operating components.
@MainActor
public protocol FacilityOperationalReporting: Facility {
	var operationalStatus: FacilityOperationalStatus { get }
}
