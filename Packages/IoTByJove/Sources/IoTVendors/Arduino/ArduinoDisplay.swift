import IoTByJove
import Observation
import SBJLocalization
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class ArduinoDisplay: @MainActor SBJStructuralPropertyOverlay, @MainActor SBJProspectiveInvariantCheckable {
	public static var propertyOverlay: SBJPropertyOverlay<ArduinoDisplay> {
		.init(read: \.feedback, write: \.control)
	}

	public let frame: JoveRegister<ArduinoR4Matrix>
	public var hasContent: Bool { frame.hasContent }

	public static let nomenclature = SBJNomenclature(
		title: "Display",
		summary: "12 by 8 monochrome LED display.",
		aliases: ["LED display", "screen", "LED matrix"]
	)
	private static let frameNomenclature = SBJNomenclature(title: "LED matrix frame", summary: "Register containing the reported frame and transport addresses.")
	private static let feedbackNomenclature = SBJNomenclature(title: "Displayed image", summary: "Last reported LED image; absent until received.")
	private static let controlNomenclature = SBJNomenclature(title: "Display image", summary: "Requested LED image. Sending a frame does not confirm display feedback.")
	private static let requestedNomenclature = SBJNomenclature(title: "Requested image", summary: "Last requested frame, not observed feedback.")
	private static let deliveryNomenclature = SBJNomenclature(title: "Frame delivery", summary: "Last transport outcome, not confirmation of the displayed image.")

	public private(set) var requested: ArduinoR4Matrix?
	public private(set) var delivery: BLEWriteResult?
	@ObservationIgnored private var requestRevision: UInt64 = 0

	@SBJFieldPresentation(excludeFrom: .editor)
	public var feedback: ArduinoR4Matrix? { frame.reported }

	@SBJFieldPresentation(excludeFrom: .editor)
	public var control: ArduinoR4Matrix {
		get { requested ?? feedback ?? ArduinoR4Matrix() }
		set {
			guard frame.canSend else { return }
			request(newValue) { _ in }
		}
	}

	public func precheck<Value>(
		_ property: KeyPath<ArduinoDisplay, Value>,
		setting value: Value,
		at path: SBJValidationKeyPath
	) throws {
		guard (property as AnyKeyPath) == (\ArduinoDisplay.control as AnyKeyPath),
			  value is ArduinoR4Matrix else { throw SBJProspectiveTransactionError.unsupportedValidation }
		guard frame.canSend else {
			throw SBJValidationError(value, at: path, "Display write endpoint unavailable.")
		}
	}

	/// Both manual and prospective assignment use the existing register send.
	/// Do not update reported feedback or treat transport delivery as feedback.
	@SBJExclude
	public func request(_ value: ArduinoR4Matrix, completion: @escaping @MainActor (BLEWriteResult) -> Void) {
		requestRevision &+= 1
		let revision = requestRevision
		requested = value
		delivery = nil
		frame.send(value) { [weak self] result in
			if let self, self.requestRevision == revision { self.delivery = result }
			completion(result)
		}
	}

	public init(device: any BLECharacteristicAccess) {
		let address = DeviceAddress(component: JoveComponent.display, category: JoveCategory.power)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(Self.frameNomenclature, for: address)
		}
		frame = .init(device: device, feedback: address, control: address)
	}
}
