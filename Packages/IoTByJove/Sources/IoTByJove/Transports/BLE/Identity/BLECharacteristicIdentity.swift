import Foundation
import CoreBluetooth

/// Comparable across short and expanded Bluetooth UUID encodings.
enum BLEUUID {
	private static let base = Data([0x00, 0x00, 0x10, 0x00, 0x80, 0x00, 0x00, 0x80, 0x5F, 0x9B, 0x34, 0xFB])

	static func canonical(_ bytes: Data) -> Data {
		switch bytes.count {
		case 2: Data([0, 0]) + bytes + base
		case 4: bytes + base
		default: bytes
		}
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
public struct BLECharacteristicIdentity: Hashable, Sendable {
	let serviceBytes: Data
	let characteristicBytes: Data

	init(service: Data, characteristic: Data) {
		serviceBytes = BLEUUID.canonical(service)
		characteristicBytes = BLEUUID.canonical(characteristic)
	}

	public var serviceIdentifier: CBUUID { CBUUID(data: serviceBytes) }
	public var identifier: CBUUID { CBUUID(data: characteristicBytes) }

	/// A session already identifies the service. Compact only its own namespace.
	var address: BLEAddress {
		BLEAddress(identity: self)
	}
}
