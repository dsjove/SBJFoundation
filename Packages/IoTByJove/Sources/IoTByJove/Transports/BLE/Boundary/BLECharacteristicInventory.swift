import CoreBluetooth
import Foundation
import SBJStructure
import SBJLocalization

/// Capture the complete property mask without retaining CoreBluetooth objects.
@SBJStructure
public struct BLECharacteristicCapabilities: OptionSet, Sendable, Hashable {
	@SBJFieldPresentation(exclude: true)
	public let rawValue: UInt
	public init(rawValue: UInt) { self.rawValue = rawValue }

	public static let broadcast = Self(rawValue: CBCharacteristicProperties.broadcast.rawValue)
	public static let read = Self(rawValue: CBCharacteristicProperties.read.rawValue)
	public static let writeWithoutResponse = Self(rawValue: CBCharacteristicProperties.writeWithoutResponse.rawValue)
	public static let write = Self(rawValue: CBCharacteristicProperties.write.rawValue)
	public static let notify = Self(rawValue: CBCharacteristicProperties.notify.rawValue)
	public static let indicate = Self(rawValue: CBCharacteristicProperties.indicate.rawValue)
	public static let authenticatedSignedWrites = Self(rawValue: CBCharacteristicProperties.authenticatedSignedWrites.rawValue)
	public static let extendedProperties = Self(rawValue: CBCharacteristicProperties.extendedProperties.rawValue)
	public static let notifyEncryptionRequired = Self(rawValue: CBCharacteristicProperties.notifyEncryptionRequired.rawValue)
	public static let indicateEncryptionRequired = Self(rawValue: CBCharacteristicProperties.indicateEncryptionRequired.rawValue)

	public var supportsRead: Bool { contains(.read) }
	public var supportsWrite: Bool { contains(.write) }
	public var supportsWriteWithoutResponse: Bool { contains(.writeWithoutResponse) }
	public var supportsNotify: Bool { contains(.notify) }
	public var supportsIndicate: Bool { contains(.indicate) }

	public static let nomenclature = SBJNomenclature(title: "Characteristic capabilities", summary: "Advertised communication capabilities, not permission or readiness.")
	private static let supportsReadNomenclature = #SBJAutoNomenclature(summary: "Advertises read support, not permission to read.")
	private static let supportsNotifyNomenclature = #SBJAutoNomenclature(summary: "Advertises notification support.")
	private static let supportsIndicateNomenclature = #SBJAutoNomenclature(summary: "Advertises indication support.")
	private static let supportsWriteNomenclature = #SBJAutoNomenclature(summary: "Supports a write with response.")
	private static let supportsWriteWithoutResponseNomenclature = #SBJAutoNomenclature(summary: "Supports a write without response.")
	private static let supportsUpdatesNomenclature = #SBJAutoNomenclature(summary: "Supports notification or indication updates.")

	public var supportsUpdates: Bool {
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
