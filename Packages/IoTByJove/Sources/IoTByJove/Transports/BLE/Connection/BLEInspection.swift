import Foundation
import CoreBluetooth
import SBJLocalization

/// One occurrence in a connected service. Ordinals are local to this inventory.
public struct BLECharacteristicReading: Identifiable, Equatable, Sendable {
	public let id: Int
	public let identity: BLECharacteristicIdentity
	public let capabilities: BLECharacteristicCapabilities
	public let ambiguous: Bool
	public let cached: Data?
	public let failure: BLEValueFailure?
	public let notifications: BLENotificationState
	public let nomenclature: SBJNomenclature?

	public var canRead: Bool { !ambiguous && capabilities.contains(.read) }
	public var uuid: String { identity.identifier.uuidString }
	public var assignedNumber: String {
		let text = uuid.uppercased()
		if text.count == 36, text.hasPrefix("0000"), text.hasSuffix("-0000-1000-8000-00805F9B34FB") {
			return String(text.dropFirst(4).prefix(4))
		}
		return text
	}

	public var label: String {
		if let title = nomenclature?.nonEmptyTitle { return title }
		return switch assignedNumber {
		case "2A00": "Device name"
		case "2A19": "Battery level"
		case "2A24": "Model"
		case "2A25": "Serial number"
		case "2A26": "Firmware"
		case "2A27": "Hardware"
		case "2A28": "Software"
		case "2A29": "Manufacturer"
		default: uuid
		}
	}

	public var isSerialNumber: Bool { assignedNumber == "2A25" }

	/// Unknown data stays binary. Only decode standard characteristics with a known format.
	public var decoded: String? {
		guard let cached, !cached.isEmpty else { return nil }
		switch assignedNumber {
		case "2A19":
			guard cached.count == 1, let level = cached.first, level <= 100 else { return nil }
			return "\(level)%"
		case "2A00", "2A24", "2A25", "2A26", "2A27", "2A28", "2A29":
			return String(data: cached, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
		default: return nil
		}
	}
}

public extension BLEDevice {
	/// Side-effect-free. Duplicate UUIDs cannot be matched to the address-keyed cache.
	var discoveredCharacteristics: [BLECharacteristicReading] {
		let entries = inventory.entries
		let groups = Dictionary(grouping: entries, by: \.identity)
		return entries.enumerated().map { index, item in
			let duplicate = groups[item.identity]?.count != 1
			return BLECharacteristicReading(
				id: index, identity: item.identity, capabilities: item.capabilities,
				ambiguous: duplicate,
				cached: duplicate ? nil : cachedValue(for: item.identity),
				failure: duplicate ? nil : valueFailure(for: item.identity),
				notifications: duplicate ? .inactive : notificationState(for: item.identity),
				nomenclature: characteristicNomenclature(for: item.identity)
			)
		}
	}
}
