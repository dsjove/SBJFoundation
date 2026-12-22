import Foundation
import CoreBluetooth
import SBJLocalization
import SBJStructure

/// One occurrence in a connected service. Ordinals are local to this inventory.
@SBJStructure
public struct BLECharacteristicReading: Identifiable, Equatable, Sendable {
	@SBJInteger(min: 0)
	public let id: Int
	public let identity: BLECharacteristicIdentity
	public let capabilities: BLECharacteristicCapabilities
	public let ambiguous: Bool
	// Cached bytes may contain serial numbers or other private device values.
	@SBJExclude
	public let cached: Data?
	public let failure: BLEValueFailure?
	public let notifications: BLENotificationState
	// Contextual display metadata is not part of the characteristic observation.
	@SBJExclude
	@SBJExcludeFromStructuralEquivalence
	public let nomenclature: SBJNomenclature?

	private static let batteryPercentRange = 0...100
	private static let idNomenclature = SBJNomenclature(title: "Inventory ordinal", summary: "Local to the current inventory, not a persistent identity.")
	private static let labelNomenclature = #SBJAutoNomenclature(summary: "Registered vendor or Bluetooth label; falls back to canonical UUID text.")
	private static let isSerialNumberNomenclature = #SBJAutoNomenclature(summary: "Identifies the standard serial-number characteristic without exposing its cached value.")
	private static let ambiguousNomenclature = #SBJAutoNomenclature(summary: "Repeated characteristic identity; individual values cannot be resolved.")
	private static let canReadNomenclature = #SBJAutoNomenclature(summary: "A readable and unambiguous characteristic; not authorization to issue a read.")
	private static let batteryPercentNomenclature = SBJNomenclature(title: BLEStandardCharacteristic.batteryLevelNomenclature.title, summary: "Last valid standard Bluetooth battery reading, in percent.")

	public var canRead: Bool { !ambiguous && capabilities.supportsRead }
	@SBJExclude
	public var uuid: String { identity.characteristicUUID }

	public var label: String {
		if let title = nomenclature?.nonEmptyTitle { return title }
		return identity.standardCharacteristic?.sbjCasePrimaryName ?? uuid
	}

	public var isSerialNumber: Bool { identity.standardCharacteristic == .serialNumber }

	/// A typed reading is available only for the standard battery characteristic.
	@SBJInteger(range: BLECharacteristicReading.batteryPercentRange)
	public var batteryPercent: UInt8? {
		guard !ambiguous, identity.standardCharacteristic == .batteryLevel, let cached, cached.count == 1,
			let level = cached.first, Self.batteryPercentRange.contains(Int(level)) else { return nil }
		return level
	}

	/// Unknown data stays binary. Only decode standard characteristics with a known format.
	@SBJExclude
	public var decoded: String? {
		guard let cached, !cached.isEmpty else { return nil }
		switch identity.standardCharacteristic {
		case .batteryLevel:
			guard let level = batteryPercent else { return nil }
			return "\(level)%"
		case .deviceName, .modelNumber, .serialNumber, .firmwareRevision, .hardwareRevision, .softwareRevision, .manufacturerName:
			return String(data: cached, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
		case nil: return nil
		}
	}
}

@SBJStructureExtension
extension BLEDevice {
	private static let discoveredCharacteristicsNomenclature = SBJNomenclature(title: "Discovered characteristics", summary: "Current inventory and cached observations; inspection does not issue reads.")
	/// Side-effect-free. Duplicate UUIDs cannot be matched to the address-keyed cache.
	public var discoveredCharacteristics: [BLECharacteristicReading] {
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
