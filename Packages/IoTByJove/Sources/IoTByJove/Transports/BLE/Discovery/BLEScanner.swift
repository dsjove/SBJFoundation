import CoreBluetooth
import SBJLocalization
import SBJStructure

@SBJStructure
public enum BLERadioState: Equatable, Sendable, SBJTextPresentable {
	case initializing
	case resetting
	case unsupported
	case permissionDenied
	case poweredOff
	case ready
	case scanning

	init(_ manager: CBManagerState, scanning: Bool) {
		switch manager {
		case .unknown: self = .initializing
		case .resetting: self = .resetting
		case .unsupported: self = .unsupported
		case .unauthorized: self = .permissionDenied
		case .poweredOff: self = .poweredOff
		case .poweredOn: self = scanning ? .scanning : .ready
		@unknown default: self = .initializing
		}
	}

	public static let initializingNomenclature = IoTNomenclature.iotBleInitializing
	public static let resettingNomenclature = IoTNomenclature.iotBleResetting
	public static let unsupportedNomenclature = IoTNomenclature.iotBleUnsupported
	public static let permissionDeniedNomenclature = IoTNomenclature.iotLinkPermissionDenied
	public static let poweredOffNomenclature = IoTNomenclature.iotBlePoweredOff
	public static let readyNomenclature = IoTNomenclature.iotBleReady
	public static let scanningNomenclature = IoTNomenclature.iotBleScanning

	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleRadio }
	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .initializing: Self.initializingNomenclature
		case .resetting: Self.resettingNomenclature
		case .unsupported: Self.unsupportedNomenclature
		case .permissionDenied: Self.permissionDeniedNomenclature
		case .poweredOff: Self.poweredOffNomenclature
		case .ready: Self.readyNomenclature
		case .scanning: Self.scanningNomenclature
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}

extension CBManagerAuthorization {
	var canStartScan: Bool {
		switch self {
		case .notDetermined, .allowedAlways:
			true
		case .restricted, .denied:
			false
		@unknown default:
			false
		}
	}
}
