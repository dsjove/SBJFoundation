import Foundation

/// A service-relative route uses four composed bytes or a full foreign UUID.
struct BLEAddress: Hashable, Sendable {
	let bytes: Data

	init(identity: BLECharacteristicIdentity) {
		let uuid = identity.characteristicBytes
		bytes = uuid.suffix(12) == identity.serviceBytes.suffix(12) ? Data(uuid.prefix(4)) : uuid
	}

	init(_ address: DeviceAddress) {
		bytes = address.pack()
	}
}

/// A peripheral UUID survives reconnects. Each connection attempt needs a fresh token.
struct BLESessionID: Hashable, Sendable {
	let peripheral: UUID
	private let attempt = UUID()

	init(peripheral: UUID) {
		self.peripheral = peripheral
	}
}

struct BLEScanID: Hashable, Sendable {
	private let generation = UUID()
}

struct BLEWrite: Hashable, Sendable {
	let id = UUID()
	func sizeFailure(maximum: Int) -> BLEWriteResult.NotSentReason? {
		guard payload.count > maximum else { return nil }
		return .payloadTooLarge(actual: payload.count, maximum: maximum)
	}

	let address: BLEAddress
	let payload: Data
	let mode: BLEWriteMode

	init(
		address: BLEAddress,
		payload: Data,
		mode: BLEWriteMode
	) {
		self.address = address
		self.payload = payload
		self.mode = mode
	}
}

/// The adapter copies error information while it still owns the underlying object.
struct BLEFailure: Equatable, Sendable {
	let domain: String
	let code: Int
}

enum BLEWriteOutcome: Equatable, Sendable {
	case notSent(BLEWriteResult.NotSentReason)
	case sentOnly
	case responseReceived
	case failure(BLEFailure)
	case timedOut
	/// The session ended before delivery could be established.
	case interrupted
}

enum BLECommand: Equatable, Sendable {
	case startScan(BLEScanID, services: [BLEServiceID])
	case stopScan(BLEScanID)
	case connect(BLESessionID, service: BLEServiceID)
	case rediscover(BLESessionID)
	case disconnect(BLESessionID)
	case read(BLESessionID, BLEAddress)
	case notifications(BLESessionID, BLEAddress, BLEInitialRead?)
	case write(BLESessionID, BLEWrite)
}

enum BLEEvent: Equatable, Sendable {
	case discovered(BLEScanID, peripheral: UUID, service: BLEServiceID, advertisedName: String?, peripheralName: String? = nil)
	case nameChanged(BLESessionID, String)
	case progress(BLESessionID, ConnectionProgress)
	/// The adapter has completed characteristic discovery.
	case ready(BLESessionID, inventory: BLECharacteristicInventory = .empty)
	case ended(BLESessionID, failure: ConnectionError?)
	case invalidated(BLESessionID, [BLEAddress])
	case radio(BLERadioState)
	case valueFailed(BLESessionID, BLEAddress, BLEValueFailure)
	case value(BLESessionID, BLEAddress, Data)
	case notificationState(BLESessionID, BLEAddress, BLENotificationState)
	case writeFinished(BLESessionID, id: UUID, outcome: BLEWriteOutcome)
}

enum BLECentralInput: Sendable {
	case submitted(BLESessionID, UUID, BLEWriteMode)
	case expired(BLESessionID, UUID)
	case uart(BLEUARTKey, BLEUARTAction)
	case command(BLECommand)
	case event(BLEEvent)
}

enum BLECentralOutput: Equatable, Sendable {
	enum Rejection: Equatable, Sendable {
		case alreadyActive
		case stale
		case notReady
		case duplicateWrite
	}

	case perform(BLECommand)
	case publish(BLEEvent)
	case rejected(BLECommand, Rejection)
}
