import Foundation

public protocol DeviceIdentifiable: Identifiable {
	var id: UUID { get }
	/// The immutable identity reference is nonisolated; its contents remain main-actor isolated.
	var names: DeviceNames { get }
}

/// Convenience access to the canonical shared name record.
@MainActor
public extension DeviceIdentifiable {
	var advertisedName: String? { names.advertised }
	var hardwareName: String? { names.hardware }
	var reportedName: String? {
		get { names.reported }
		nonmutating set { names.reported = newValue }
	}
	var name: String {
		get { names.displayName }
		nonmutating set { names.reported = newValue }
	}
}

@MainActor
public protocol DeviceScanning: AnyObject {
	var scanning: Bool { get set }
}

@MainActor
public protocol DeviceScanner: DeviceScanning {
	associatedtype Device: DeviceIdentifiable
	var devices: [Device] { get }
}
