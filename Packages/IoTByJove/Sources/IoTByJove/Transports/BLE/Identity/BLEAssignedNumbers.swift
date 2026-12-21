import SBJLocalization
import SBJStructure

/// Bluetooth SIG assigned GATT services used by the transport.
/// Other standard and custom services remain valid BLEServiceIdentity values.
@SBJStructure
public enum BLEStandardService: UInt16, CaseIterable, Sendable {
	case deviceInformation = 0x180A
	case battery = 0x180F

	public static let deviceInformationNomenclature = SBJNomenclature(title: "Device Information")
	public static let batteryNomenclature = SBJNomenclature(title: "Battery Service")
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

	public static let deviceNameNomenclature = SBJNomenclature(title: "Device name")
	public static let batteryLevelNomenclature = SBJNomenclature(title: "Battery level")
	public static let modelNumberNomenclature = SBJNomenclature(title: "Model")
	public static let serialNumberNomenclature = SBJNomenclature(title: "Serial number")
	public static let firmwareRevisionNomenclature = SBJNomenclature(title: "Firmware")
	public static let hardwareRevisionNomenclature = SBJNomenclature(title: "Hardware")
	public static let softwareRevisionNomenclature = SBJNomenclature(title: "Software")
	public static let manufacturerNameNomenclature = SBJNomenclature(title: "Manufacturer")
}
