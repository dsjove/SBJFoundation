import SBJLocalization
import SBJStructure

public extension ConnectionState {
	var symbol: SBJSymbol {
		switch self {
		case .disconnected:
			.system("cable.connector.slash")
		case .connecting:
			.system("arrow.triangle.2.circlepath")
		case .connected:
			.system("cable.connector")
		}
	}
}

@SBJNomenclatureEnum
extension ConnectionState: SBJTextPresentable {
	public static let disconnectedNomenclature = IoTNomenclature.iotDisconnected
	public static let connectingNomenclature = IoTNomenclature.iotConnecting
	public static let connectedNomenclature = IoTNomenclature.iotConnected

	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotConnection }

	public var stateNomenclature: SBJNomenclature {
		switch self {
		case .disconnected(let error): error?.valueNomenclature ?? Self.disconnectedNomenclature
		case .connecting(let progress): progress.valueNomenclature
		case .connected: Self.connectedNomenclature
		}
	}

	public var presentedValue: String { stateNomenclature.title }
	public var accessibilityValue: String? { stateNomenclature.accessibility.accessibilityLabel }
}

@SBJNomenclatureEnum
extension ConnectionProgress: SBJTextPresentable {
	public static let initiatingNomenclature = IoTNomenclature.iotConnecting
	public static let establishingNomenclature = IoTNomenclature.iotLinkEstablishing
	public static let discoveringNomenclature = IoTNomenclature.iotLinkDiscovering
	public static let configuringNomenclature = IoTNomenclature.iotLinkConfiguring

	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkProgress }

	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .initiating: Self.initiatingNomenclature
		case .establishing: Self.establishingNomenclature
		case .discovering: Self.discoveringNomenclature
		case .configuring: Self.configuringNomenclature
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}

@SBJNomenclatureEnum
extension ConnectionError.Reason: SBJTextPresentable {
	public static let unavailableNomenclature = IoTNomenclature.iotLinkUnavailable
	public static let permissionDeniedNomenclature = IoTNomenclature.iotLinkPermissionDenied
	public static let deviceUnavailableNomenclature = IoTNomenclature.iotLinkDeviceUnavailable
	public static let timedOutNomenclature = IoTNomenclature.iotLinkTimedOut
	public static let connectionFailedNomenclature = IoTNomenclature.iotLinkConnectionFailed
	public static let incompatibleDeviceNomenclature = IoTNomenclature.iotLinkIncompatibleDevice
	public static let discoveryFailedNomenclature = IoTNomenclature.iotLinkDiscoveryFailed
	public static let connectionLostNomenclature = IoTNomenclature.iotLinkConnectionLost

	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkReason }

	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .unavailable: Self.unavailableNomenclature
		case .permissionDenied: Self.permissionDeniedNomenclature
		case .deviceUnavailable: Self.deviceUnavailableNomenclature
		case .timedOut: Self.timedOutNomenclature
		case .connectionFailed: Self.connectionFailedNomenclature
		case .incompatibleDevice: Self.incompatibleDeviceNomenclature
		case .discoveryFailed: Self.discoveryFailedNomenclature
		case .connectionLost: Self.connectionLostNomenclature
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}

extension ConnectionError: SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkFailure }

	public var valueNomenclature: SBJNomenclature {
		reason.valueNomenclature
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}
