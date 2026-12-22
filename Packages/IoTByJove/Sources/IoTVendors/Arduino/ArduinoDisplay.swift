import IoTByJove
import SBJLocalization
import SBJStructure

@MainActor
@SBJStructure(structuralEquivalence: false)
public final class ArduinoDisplay {
	public let frame: JoveRegister<ArduinoR4Matrix>
	public var hasContent: Bool { frame.hasContent }
	private static let frameNomenclature = SBJNomenclature(title: "LED matrix frame", summary: "Reported display frame; applying an edited draft is a separate command.")

	public init(device: any BLECharacteristicAccess) {
		let address = DeviceAddress(component: JoveComponent.display, category: JoveCategory.power)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(Self.frameNomenclature, for: address)
		}
		frame = .init(device: device, feedback: address, control: address)
	}
}
