import Foundation
import IoTByJove
import SBJLocalization
import Observation
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class PFDevice<M: PFMeta>: DeviceIdentifiable, PFDeviceTransmitter {
	public nonisolated let id: UUID
	@SBJExclude
	public let info: M
	public nonisolated let names: DeviceNames

	private let transmitter: any PFTransmitter
	private var pinged: Date

	public init(info: M, transmitter: any PFTransmitter) {
		id = info.installationID ?? UUID(sbjZeroPaddedBytes: info.id)
		self.info = info
		names = DeviceNames(hardware: "Power Functions", reported: info.reportedName, fallback: "Power Functions")
		self.transmitter = transmitter
		pinged = Date()
	}

	@SBJInteger(range: PFCommand.channelRange)
	public var channel: UInt8 { info.channel }
	public var mode: PFMode { info.mode }
	@SBJNumber(min: 0)
	public var timeout: TimeInterval { info.timeout }
	public var lastSeen: Date { pinged }

	public static var namesNomenclature: SBJNomenclature { DeviceNames.nomenclature }
	public static var channelNomenclature: SBJNomenclature { PFCommand.channelNomenclature }
	public static var timeoutNomenclature: SBJNomenclature {
		.init(title: "Presence timeout", summary: "Seconds without an RFID observation; zero disables expiry.")
	}
	public static var lastSeenNomenclature: SBJNomenclature {
		.init(title: "Last sighting", summary: "Host time of the last presence observation, not proof of connection.")
	}
	public static var pfConnectionStateNomenclature: SBJNomenclature { IoTNomenclature.iotConnection }

	public var pfConnectionState: ConnectionState { transmitter.pfConnectionState }

	public func ping() {
		pinged = Date()
	}

	public func hasTimedOut(referenceDate: Date) -> Bool {
		guard !info.timeout.isZero else { return false }
		return referenceDate.timeIntervalSince(pinged) >= info.timeout
	}

	public func transmit(port: PFPort, power: Int8) {
		transmitter.transmit(cmd: PFCommand(channel: info.channel, port: port, power: power, mode: info.mode))
	}
}
