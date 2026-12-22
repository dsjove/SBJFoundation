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

	private static let initializingNomenclature = IoTNomenclature.iotBleInitializing
	private static let resettingNomenclature = IoTNomenclature.iotBleResetting
	private static let unsupportedNomenclature = IoTNomenclature.iotBleUnsupported
	private static let permissionDeniedNomenclature = IoTNomenclature.iotLinkPermissionDenied
	private static let poweredOffNomenclature = IoTNomenclature.iotBlePoweredOff
	private static let readyNomenclature = IoTNomenclature.iotBleReady
	private static let scanningNomenclature = IoTNomenclature.iotBleScanning

	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleRadio }
	public var valueNomenclature: SBJNomenclature {
		Self.sbjCaseNomenclature(for: sbjCaseName) ?? .init(title: sbjCasePrimaryName)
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
