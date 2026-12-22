import IoTByJove

/// A logical facility backed by a single BLE peripheral.
@MainActor
public protocol BLEFacility: Facility {
	var device: BLEDevice { get }
}

public extension BLEFacility {
	var names: DeviceNames { device.names }
	var bleDevice: BLEDevice? { device }
}
