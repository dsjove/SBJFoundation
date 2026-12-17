import CoreBluetooth
import Foundation

/// Capture the complete property mask without retaining CoreBluetooth objects.
struct BLECharacteristicCapabilities: OptionSet, Sendable, Hashable {
	let rawValue: UInt

	static let broadcast = Self(rawValue: CBCharacteristicProperties.broadcast.rawValue)
	static let read = Self(rawValue: CBCharacteristicProperties.read.rawValue)
	static let writeWithoutResponse = Self(rawValue: CBCharacteristicProperties.writeWithoutResponse.rawValue)
	static let write = Self(rawValue: CBCharacteristicProperties.write.rawValue)
	static let notify = Self(rawValue: CBCharacteristicProperties.notify.rawValue)
	static let indicate = Self(rawValue: CBCharacteristicProperties.indicate.rawValue)
	static let authenticatedSignedWrites = Self(rawValue: CBCharacteristicProperties.authenticatedSignedWrites.rawValue)
	static let extendedProperties = Self(rawValue: CBCharacteristicProperties.extendedProperties.rawValue)
	static let notifyEncryptionRequired = Self(rawValue: CBCharacteristicProperties.notifyEncryptionRequired.rawValue)
	static let indicateEncryptionRequired = Self(rawValue: CBCharacteristicProperties.indicateEncryptionRequired.rawValue)

	var supportsUpdates: Bool {
		contains(.notify) || contains(.indicate)
	}

	func writeMode(preferred: BLEWriteMode) -> BLEWriteMode? {
		switch (contains(.write), contains(.writeWithoutResponse)) {
		case (true, true): preferred
		case (true, false): .withResponse
		case (false, true): .withoutResponse
		case (false, false): nil
		}
	}
}

/// Discovery order distinguishes duplicate instances for the lifetime of this snapshot.
struct BLECharacteristicInventory: Equatable, Sendable {
	struct Entry: Equatable, Sendable {
		let identity: BLECharacteristicIdentity
		let capabilities: BLECharacteristicCapabilities
	}

	let entries: [Entry]
	static let empty = Self(entries: [])

	func permitsReadiness(composed: Bool) -> Bool {
		entries.contains { !composed || $0.identity.address.bytes.count == 4 }
	}
}
