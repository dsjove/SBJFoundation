import IoTByJove
import SBJLocalization

@MainActor
public final class ArduinoDisplay {
	public let frame: JoveRegister<ArduinoR4Matrix>

	public init(device: any BLECharacteristicAccess) {
		let address = DeviceAddress(component: JoveComponent.display, category: JoveCategory.power)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "LED matrix frame"), for: address)
		}
		frame = .init(device: device, feedback: address, control: address)
	}
}
