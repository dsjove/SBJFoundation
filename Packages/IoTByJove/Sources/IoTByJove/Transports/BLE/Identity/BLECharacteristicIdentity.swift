import Foundation
import CoreBluetooth
import SBJStructure
import SBJLocalization

/// Bluetooth-specific canonicalization of raw snapshots and validated textual identifiers.
/// The byte algorithm does not require a live CoreBluetooth UUID or extend arbitrary Data.
enum BLEUUID {
	private static let base = Data([0x00, 0x00, 0x10, 0x00, 0x80, 0x00, 0x00, 0x80, 0x5F, 0x9B, 0x34, 0xFB])

	static func canonical(_ bytes: Data) -> Data {
		switch bytes.count {
		case 2: Data([0, 0]) + bytes + base
		case 4: bytes + base
		default: bytes
		}
	}

	/// Assigned 16-bit UUIDs use the Bluetooth base namespace, in network byte order.
	static func assignedNumber(_ bytes: Data) -> UInt16? {
		let expanded = canonical(bytes)
		guard expanded.count == 16, expanded.prefix(2) == Data([0, 0]),
			expanded.suffix(12) == base else { return nil }
		return expanded.dropFirst(2).prefix(2).reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
	}

	static func bytes(for assignedNumber: UInt16) -> Data {
		Data([UInt8(assignedNumber >> 8), UInt8(truncatingIfNeeded: assignedNumber)])
	}

	static func parse(_ text: String) -> CBUUID? {
		switch text.utf8.count {
		case 4, 8:
			guard text.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
		case 36:
			guard UUID(uuidString: text) != nil else { return nil }
		default:
			return nil
		}
		return CBUUID(string: text)
	}
}

/// A service-qualified UUID. A live characteristic object belongs to a single connection attempt.
@SBJStructure
public struct BLECharacteristicIdentity: Hashable, Sendable {
	@SBJExclude
	let serviceBytes: Data
	@SBJExclude
	let characteristicBytes: Data

	init(service: Data, characteristic: Data) {
		serviceBytes = BLEUUID.canonical(service)
		characteristicBytes = BLEUUID.canonical(characteristic)
	}

	public var serviceUUID: String { serviceIdentifier.uuidString }
	public var characteristicUUID: String { identifier.uuidString }

	/// Recognize only UUIDs in the Bluetooth base namespace.
	public var standardCharacteristic: BLEStandardCharacteristic? {
		BLEUUID.assignedNumber(characteristicBytes).flatMap(BLEStandardCharacteristic.init(rawValue:))
	}

	public static let standardCharacteristicNomenclature = #SBJAutoNomenclature(summary: "Recognized Bluetooth SIG characteristic; absent for unknown UUIDs.")
	public static let nomenclature = SBJNomenclature(title: "Bluetooth characteristic identity", summary: "A characteristic qualified by its service.")
	public static let serviceUUIDNomenclature = #SBJAutoNomenclature(summary: "The service containing this characteristic.")
	public static let characteristicUUIDNomenclature = #SBJAutoNomenclature(summary: "The characteristic identifier within that service.")

	@SBJExclude
	public var serviceIdentifier: CBUUID { CBUUID(data: serviceBytes) }
	@SBJExclude
	public var identifier: CBUUID { CBUUID(data: characteristicBytes) }

	/// A session already identifies the service. Compact only its own namespace.
	@SBJExclude
	var address: BLEAddress {
		BLEAddress(identity: self)
	}
}
