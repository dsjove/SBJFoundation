import IoTByJove

/// A standalone docking sensor or a projection of a larger physical session.
public typealias DockingFacility = ComponentFacility<DockingFeedback?>

public extension BLEComponentScope {
	/// The application selects the firmware address and interprets its byte.
	func docking(
		at address: DeviceAddress,
		decode: @escaping @MainActor (UInt8) -> DockingState?
	) -> DockingFeedback {
		device.registerCharacteristicNomenclature(DockingFeedback.stateNomenclature, for: address)
		return DockingFeedback(register: register(UInt8.self, feedback: address), decode: decode)
	}
}

public extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	/// For deployments where docking is the entire discoverable facility.
	static func docking(
		_ service: BLEServiceIdentity,
		address: DeviceAddress,
		decode: @escaping @MainActor (UInt8) -> DockingState?
	) -> Self {
		Self(service) { device in
			BLEComponentSession(device: device) { scope in
				scope.docking(at: address, decode: decode)
			}.facility()
		}
	}
}
