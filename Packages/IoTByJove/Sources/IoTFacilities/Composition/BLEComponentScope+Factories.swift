import IoTByJove
import IoTVendors

/// Lifecycle-aware factories for common hardware components. Application
/// models remain ordinary typed Swift values and can add other factories.
public extension BLEComponentScope {
	func matrix() -> ArduinoDisplay {
		own(ArduinoDisplay(device: device)) { $0.frame.invalidate() }
	}

	func rfid(
		at address: DeviceAddress,
		observe: (@MainActor (SampledRFIDDetection) -> Void)? = nil
	) -> BLERFIDProducer {
		let reader = own(BLERFIDProducer(
			device: device,
			component: address.component,
			category: address.category,
			subCategory: address.subCategory,
			channel: address.channel
		)) { $0.invalidate() }
		if let observe { _ = reader.subscribe(observe) }
		return reader
	}

	func register<Payload: IoTSerializable>(
		_ payload: Payload.Type,
		feedback: DeviceAddress,
		control: DeviceAddress? = nil
	) -> JoveRegister<Payload> {
		own(JoveRegister<Payload>(device: device, feedback: feedback, control: control)) { $0.invalidate() }
	}

	/// The route expires with this component generation, even if the peripheral
	/// is later reconnected by another owner.
	func powerFunctions(at address: DeviceAddress) -> PFBLETransmitter {
		PFBLETransmitter(
			device: device,
			component: address.component,
			category: address.category,
			subCategory: address.subCategory,
			available: { [weak self] in self?.isActive == true }
		)
	}
}

public extension BLEComponentScope {
	/// Record observations in the installation's registry only while connected.
	func rfid(
		at address: DeviceAddress,
		recordingIn locations: RFIDLocations,
		location: String
	) -> BLERFIDProducer {
		rfid(at: address) { [device] sample in
			guard device.connectionState == .connected else { return }
			locations.record(sample, station: device.id, location: location)
		}
	}
}

public extension FacilityOperationalStatus {
	@MainActor
	init(reader: BLERFIDProducer, device: BLEDevice) {
		if let sample = reader.currentRFID {
			self.init(sighting: .init(station: device.id, location: device.name, sample: sample))
		} else {
			self.init()
		}
	}
}
