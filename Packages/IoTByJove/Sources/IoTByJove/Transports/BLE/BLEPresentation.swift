import SBJLocalization

extension BLEServiceIdentity: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleService }
	public var presentedValue: String { name }
	public var accessibilityValue: String? { name }
}

extension BLEWriteResult: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotBleWrite }

	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .notSent: IoTNomenclature.iotBleNotSent
		case .sentOnly: IoTNomenclature.iotBleSentOnly
		case .responseReceived: IoTNomenclature.iotBleResponseReceived
		case .error: IoTNomenclature.iotBleWriteError
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
}
