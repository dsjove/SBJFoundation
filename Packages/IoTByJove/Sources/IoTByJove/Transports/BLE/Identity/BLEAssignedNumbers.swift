import SBJLocalization
import SBJStructure

/// Bluetooth SIG assigned GATT services used by the transport.
/// Other standard and custom services remain valid BLEServiceIdentity values.
@SBJStructure
public enum BLEStandardService: UInt16, CaseIterable, Sendable {
	case deviceInformation = 0x180A
	case battery = 0x180F

	private static let deviceInformationNomenclature = SBJNomenclature(title: "Device Information")
	private static let batteryNomenclature = SBJNomenclature(title: "Battery Service")
}

/// Bluetooth SIG assigned GATT characteristics interpreted by the transport.
/// This is a supported subset, not the complete Assigned Numbers registry.
@SBJStructure
public enum BLEStandardCharacteristic: UInt16, CaseIterable, Sendable {
	case deviceName = 0x2A00
	case batteryLevel = 0x2A19
	case modelNumber = 0x2A24
	case serialNumber = 0x2A25
	case firmwareRevision = 0x2A26
	case hardwareRevision = 0x2A27
	case softwareRevision = 0x2A28
	case manufacturerName = 0x2A29

	private static let deviceNameNomenclature = SBJNomenclature(title: "Device name")
	static let batteryLevelNomenclature = SBJNomenclature(title: "Battery level")
	private static let modelNumberNomenclature = SBJNomenclature(title: "Model")
	private static let serialNumberNomenclature = SBJNomenclature(title: "Serial number")
	private static let firmwareRevisionNomenclature = SBJNomenclature(title: "Firmware")
	private static let hardwareRevisionNomenclature = SBJNomenclature(title: "Hardware")
	private static let softwareRevisionNomenclature = SBJNomenclature(title: "Software")
	private static let manufacturerNameNomenclature = SBJNomenclature(title: "Manufacturer")
}
