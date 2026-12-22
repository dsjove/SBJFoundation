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

extension ConnectionState: SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotConnection }

	public var stateNomenclature: SBJNomenclature {
		switch self {
		case .disconnected(let error): error?.valueNomenclature ?? Self.sbjCaseNomenclature(for: sbjCaseName) ?? .init(title: sbjCasePrimaryName)
		case .connecting(let progress): progress.valueNomenclature
		case .connected: Self.sbjCaseNomenclature(for: sbjCaseName) ?? .init(title: sbjCasePrimaryName)
		}
	}

	public var presentedValue: String { stateNomenclature.title }
	public var accessibilityValue: String? { stateNomenclature.accessibility.accessibilityLabel }
}

extension ConnectionProgress: SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkProgress }

	public var valueNomenclature: SBJNomenclature {
		Self.sbjCaseNomenclature(for: sbjCaseName) ?? .init(title: sbjCasePrimaryName)
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}

extension ConnectionError.Reason: SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotLinkReason }

	public var valueNomenclature: SBJNomenclature {
		Self.sbjCaseNomenclature(for: sbjCaseName) ?? .init(title: sbjCasePrimaryName)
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
