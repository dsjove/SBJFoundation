import CoreBluetooth
import SBJLocalization

public enum BLERadioState: Equatable, Sendable, SBJNomenclatureProviding, SBJTextPresentable {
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

	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleRadio }
	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .initializing: IoTNomenclature.iotBleInitializing
		case .resetting: IoTNomenclature.iotBleResetting
		case .unsupported: IoTNomenclature.iotBleUnsupported
		case .permissionDenied: IoTNomenclature.iotLinkPermissionDenied
		case .poweredOff: IoTNomenclature.iotBlePoweredOff
		case .ready: IoTNomenclature.iotBleReady
		case .scanning: IoTNomenclature.iotBleScanning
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
