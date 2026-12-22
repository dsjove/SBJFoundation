import Foundation

public protocol DeviceIdentifiable: Identifiable {
	var id: UUID { get }
	/// The immutable identity reference is nonisolated; its contents remain main-actor isolated.
	var names: DeviceNames { get }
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
