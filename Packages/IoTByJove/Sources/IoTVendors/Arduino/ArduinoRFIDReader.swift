import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// The Arduino reader owns expiry. The Apple sampler consumes its detections
/// (including the empty UID at expiry) without a competing host deadline.
@MainActor
@SBJStructure(structuralEquivalence: false)
public final class ArduinoRFIDReader {
	public let observations: BLERFIDProducer
	public let timeout: JoveRegister<UInt32>
	private weak var device: (any BLECharacteristicAccess)?

	/// Seconds; zero disables expiry. Fits an unsigned millisecond duration.
	public static let maximumTimeoutSeconds: UInt32 = UInt32.max / 1_000
	public static let defaultTimeoutSeconds: UInt32 = 60

	private static let observationsNomenclature = SBJNomenclature(
		title: "RFID observations", summary: "Current reader-reported sample; an empty UID clears it.")
	private static let timeoutNomenclature = SBJNomenclature(
		title: "RFID timeout", summary: "Station-owned silence fallback in seconds. Zero disables the fallback, not measured departure.")

	public static func detectionAddress(reader: UInt8 = 0) -> DeviceAddress {
		.init(component: JoveComponent.system, category: JoveCategory.address,
			subCategory: EmptySubCategory(reader), channel: PropertyChannel.feedback)
	}

	public static func timeoutAddress(reader: UInt8 = 0) -> DeviceAddress {
		.init(component: JoveComponent.system, category: JoveCategory.calibration,
			subCategory: EmptySubCategory(reader), channel: PropertyChannel.property)
	}

	public init(device: any BLECharacteristicAccess, reader: UInt8 = 0) {
		self.device = device
		let detection = Self.detectionAddress(reader: reader)
		let setting = Self.timeoutAddress(reader: reader)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(Self.timeoutNomenclature, for: setting)
		}
		observations = .init(device: device, component: detection.component, category: detection.category,
			subCategory: detection.subCategory, channel: detection.channel, silenceThresholdSecs: 0)
		timeout = .init(device: device, feedback: setting, control: setting)
	}

	/// Only an explicit request writes the property. The reported value is
	/// updated by the device, not the local draft nor the ATT acknowledgement.
	@SBJExclude
	public func requestTimeout(_ seconds: UInt32, allowed: @escaping @MainActor () -> Bool = { true },
		completion: @escaping @MainActor (BLEWriteResult) -> Void) {
		guard seconds <= Self.maximumTimeoutSeconds, allowed() else {
			completion(.notSent(.rejected))
			return
		}
		guard timeout.canSend else { completion(.notSent(.unsupported)); return }
		timeout.send(seconds, mode: .withResponse) { [weak self] result in
			if case .responseReceived = result, let self {
				_ = self.device?.request(value: self.timeout.feedbackAddress)
			}
			completion(result)
		}
	}

	@SBJExclude
	public func resetFeedback() {
		observations.resetRFID()
		timeout.resetFeedback()
	}

	@SBJExclude
	public func invalidate() {
		observations.invalidate()
		timeout.invalidate()
		device = nil
	}
}
