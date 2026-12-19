import IoTByJove
import IoTVendors

public extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	static func circuitCube(
		wiring: CubeWiring,
		locations: RFIDLocations? = nil,
		delivery: CircuitCube.PowerDelivery = .paced
	) -> Self {
		Self(CircuitCube.Service, hardwareName: "Circuit Cube") { device in
			[CubeFacility(device: device, wiring: wiring, locations: locations, delivery: delivery)]
		}
	}

	static func rfidStation(
		_ service: BLEServiceIdentity,
		address: DeviceAddress,
		locations: RFIDLocations,
		location: @escaping @MainActor (BLEDevice) -> String = { $0.name },
		hasDisplay: Bool = false,
		icon: FacilityIcon = .generic,
		forwardTo consumer: (any RFIDConsumer)? = nil
	) -> Self {
		Self(service) { device in
			[RFIDStation(
				device: device, location: location(device), locations: locations,
				address: address, hasDisplay: hasDisplay, icon: icon, forwardTo: consumer
			)]
		}
	}
}
