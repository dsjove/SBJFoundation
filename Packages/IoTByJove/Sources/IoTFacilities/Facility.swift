import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// An application-defined operational identity. Keep id and connection stable
/// for the lifetime of this instance. Observable names update repository order.
@MainActor
public protocol Facility: AnyObject {
	var id: UUID { get }
	var names: DeviceNames { get }
	var name: String { get }
	var icon: FacilityIcon { get }
	var nomenclature: SBJNomenclature { get }
	var connection: FacilityConnection { get }
	/// Physical BLE identity for inspection, if this facility represents one peripheral.
	var bleDevice: BLEDevice? { get }
	var autoConnects: Bool { get }
	var canOperate: Bool { get }
	/// Start any required asynchronous stop before releasing the connection.
	/// A nil task means the host may release immediately; it is not stop evidence.
	func prepareDisconnect() -> Task<Bool, Never>?
	/// Cancel facility-specific work and subscriptions on permanent removal.
	func didRemove()
}

public extension Facility {
	var name: String { names.displayName }
	var icon: FacilityIcon { .generic }
	var nomenclature: SBJNomenclature { .init(title: name) }
	var autoConnects: Bool { true }
	var canOperate: Bool { connectionState == .connected }
	func prepareDisconnect() -> Task<Bool, Never>? { nil }
	var connectionState: ConnectionState { connection.state }
	var bleDevice: BLEDevice? { nil }
	func didRemove() {}
}

/// An explicit application action. Stopping outputs and closing a link
/// are distinct operations. The facility owns the vendor-specific stop sequence.
@MainActor
public protocol StoppableFacility: Facility {
	func fullStop()
}

/// Host-owned connection admission and shutdown for a live facility.
@MainActor
public protocol FacilityConnectionControlling: Facility {
    var connectionAdmission: ((Bool) -> Bool)? { get set }
    var connectionRequest: ((Bool) -> Void)? { get set }
}

public extension FacilityConnectionControlling {
    func validateConnectionRequest(_ requested: Bool, at path: SBJValidationKeyPath) throws {
        guard connectionAdmission?(requested) == true else {
            throw SBJValidationError(requested, at: path, "Connection request is unavailable.")
        }
    }
}
