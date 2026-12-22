import SBJLocalization
import SBJStructure

extension BLEServiceIdentity: SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleService }
	public var presentedValue: String { name }
	public var accessibilityValue: String? { name }
}

extension BLEWriteResult: SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleWrite }

	public var valueNomenclature: SBJNomenclature {
		Self.sbjCaseNomenclature(for: sbjCaseName) ?? .init(title: sbjCasePrimaryName)
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}
