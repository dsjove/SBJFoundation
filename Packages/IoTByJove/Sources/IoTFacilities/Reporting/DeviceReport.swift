import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// Detached values only. A structural edit has no route to a peripheral.
@SBJStructure
public struct CharacteristicStatus: Codable, Equatable {
	public var identifier: String = ""
	public var title: String = ""
	public var readable: Bool = false
	public var supportsUpdates: Bool = false
	public var supportsWrite: Bool = false
	public var supportsWriteWithoutResponse: Bool = false
	public var notify: Bool = false
	public var indicate: Bool = false
	public var repeatedIdentifier: Bool = false
	public var cachedBytes: Int = 0
	public var hasValue: Bool = false
	public var value: String = ""
	public var failure: String = ""

	public init() {}

	public init(_ reading: BLECharacteristicReading, disclose: Bool = false) {
		identifier = reading.uuid
		title = reading.label
		readable = reading.canRead
		supportsUpdates = reading.capabilities.supportsUpdates
		supportsWrite = reading.capabilities.contains(.write)
		supportsWriteWithoutResponse = reading.capabilities.contains(.writeWithoutResponse)
		notify = reading.capabilities.contains(.notify)
		indicate = reading.capabilities.contains(.indicate)
		repeatedIdentifier = reading.ambiguous
		cachedBytes = reading.cached?.count ?? 0
		hasValue = reading.cached != nil
		if disclose { value = reading.decoded ?? "" }
		if let error = reading.failure { failure = String(describing: error) }
	}
}

@SBJStructure
public struct OutputStatus: Codable, Equatable {
	static let idlePercentNomenclature = SBJNomenclature(title: "Idle threshold", summary: "Motor requests below this magnitude become zero.")
	static let measuredPercentNomenclature = SBJNomenclature(title: "Measured output", summary: "Hardware feedback only. Missing means unknown.")
	public var name: String = ""
	public var idlePercent: Double? = nil
	public var requestedPercent: Double = 0
	public var calibratedPercent: Double = 0
	public var sensedLightPercent: Double? = nil
	public var lightCalibrationPercent: Double? = nil
	public var measuredPercent: Double? = nil
	public var delivery: String = ""

	public init() {}

	@MainActor
	public init<Outcome>(_ channel: PowerChannel<Outcome>) {
		name = channel.nomenclature.title
		if case .motor(let idle) = channel.role { idlePercent = idle }
		requestedPercent = channel.control
		calibratedPercent = channel.role.calibrated(channel.control) ?? 0
		measuredPercent = channel.feedback
		delivery = channel.deliveryDescription
	}

	private static let sensedLightPercentNomenclature = SBJNomenclature(title: "Light sensor", summary: "Independent sensor reading in percent.")
	private static let lightCalibrationPercentNomenclature = SBJNomenclature(title: "Reported light calibration")
	static let requestedPercentNomenclature = SBJNomenclature(title: "Requested power", summary: "User setting in percent.")
	private static let calibratedPercentNomenclature = SBJNomenclature(title: "Calibrated command", summary: "Command after host calibration. Device-side calibration may change the physical output.")
}

@SBJStructure
public struct DeviceStatus: Codable, Equatable {
	public var name: String = ""
	public var hardwareName: String? = nil
	public var advertisedName: String? = nil
	public var apiName: String? = nil
	public var reportedName: String? = nil
	public var selected: Bool = false
	public var reference: String = ""
	public var service: String = ""
	public var connection: String = ""
	public var characteristics: [CharacteristicStatus] = []
	public var requestedOutputs: [OutputStatus] = []
	public var battery: String = ""

	public init() {}

	private static let hardwareNameNomenclature = IoTNomenclature.iotNameHardware
	private static let advertisedNameNomenclature = IoTNomenclature.iotNameAdvertised
	private static let apiNameNomenclature = IoTNomenclature.iotNameApi
	private static let reportedNameNomenclature = IoTNomenclature.iotNameReported
	private static let connectionNomenclature = IoTNomenclature.iotConnection
	private static let requestedOutputsNomenclature = SBJNomenclature(title: "Power channels", aliases: ["motors", "lights"])
	private static let batteryNomenclature = SBJNomenclature(title: "Battery reading", summary: "Last reported voltage or its availability.")
}

extension DeviceStatus {
	@MainActor
	public mutating func setNames(_ names: DeviceNames) {
		name = names.displayName
		hardwareName = names.hardware
		advertisedName = names.advertised
		apiName = names.api
		reportedName = names.reported
	}
}

/// Keep session identity and request counters outside the model-visible document.
public struct DeviceReport: Equatable {
	public let sessionID: UUID
	public let revisions: [UInt64]
	public let status: DeviceStatus

	public init(
		sessionID: UUID,
		revisions: [UInt64] = [],
		status: DeviceStatus
	) {
		self.sessionID = sessionID
		self.revisions = revisions
		self.status = status
	}

	@MainActor
	public init(
		device: BLEDevice,
		sessionID: UUID,
		revisions: [UInt64] = [],
		requests: [OutputStatus] = [],
		battery: String = "",
		disclose: (BLECharacteristicReading) -> Bool = { _ in false }
	) {
		var value = DeviceStatus()
		value.setNames(device.names)
		value.service = device.service.name
		value.connection = device.connectionState.presentedValue
		value.characteristics = device.discoveredCharacteristics.map {
			CharacteristicStatus($0, disclose: disclose($0))
		}
		value.requestedOutputs = requests
		value.battery = battery
		self.init(sessionID: sessionID, revisions: revisions, status: value)
	}
}
