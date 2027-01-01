import IoTByJove
import IoTVendors

/// Lifecycle-aware factories for common hardware components. Application
/// models remain ordinary typed Swift values and can add other factories.
public extension BLEComponentScope {
	func matrix() -> ArduinoDisplay {
		own(ArduinoDisplay(device: device)) { $0.invalidate() }
	}

	/// A firmware-managed Arduino reader and its indexed timeout property share
	/// the physical session and are retired together.
	func arduinoRFID(
		reader number: UInt8 = 0,
		observe: (@MainActor (SampledRFIDDetection) -> Void)? = nil
	) -> ArduinoRFIDReader {
		let reader = own(ArduinoRFIDReader(device: device, reader: number)) { $0.invalidate() }
		if let observe { _ = reader.observations.subscribe(observe) }
		onConnection { state in
			if state != .connected { reader.resetFeedback() }
		}
		return reader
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
		onConnection { state in
			if state != .connected { reader.resetRFID() }
		}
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

public extension FacilityOperationalStatus {
	@MainActor
	init(reader: BLERFIDProducer, device: BLEDevice) {
		if device.connectionState == .connected, let sample = reader.currentRFID {
			self.init(rfidObservation: .init(station: device.id, location: device.name, sample: sample))
		} else {
			self.init()
		}
	}
}
