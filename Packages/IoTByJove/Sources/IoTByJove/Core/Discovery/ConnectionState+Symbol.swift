import SBJLocalization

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

extension ConnectionState: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotConnection }

	public var stateNomenclature: SBJNomenclature {
		switch self {
		case .disconnected(let error): error?.valueNomenclature ?? IoTNomenclature.iotDisconnected
		case .connecting(let progress): progress.valueNomenclature
		case .connected: IoTNomenclature.iotConnected
		}
	}

	public var presentedValue: String { stateNomenclature.title }
	public var accessibilityValue: String? { stateNomenclature.accessibility.accessibilityLabel }
}

extension ConnectionProgress: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkProgress }

	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .initiating: IoTNomenclature.iotConnecting
		case .establishing: IoTNomenclature.iotLinkEstablishing
		case .discovering: IoTNomenclature.iotLinkDiscovering
		case .configuring: IoTNomenclature.iotLinkConfiguring
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}

extension ConnectionError.Reason: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkReason }

	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .unavailable: IoTNomenclature.iotLinkUnavailable
		case .permissionDenied: IoTNomenclature.iotLinkPermissionDenied
		case .deviceUnavailable: IoTNomenclature.iotLinkDeviceUnavailable
		case .timedOut: IoTNomenclature.iotLinkTimedOut
		case .connectionFailed: IoTNomenclature.iotLinkConnectionFailed
		case .incompatibleDevice: IoTNomenclature.iotLinkIncompatibleDevice
		case .discoveryFailed: IoTNomenclature.iotLinkDiscoveryFailed
		case .connectionLost: IoTNomenclature.iotLinkConnectionLost
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}

extension ConnectionError: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkFailure }

	public var valueNomenclature: SBJNomenclature {
		reason.valueNomenclature
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}
