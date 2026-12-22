import Foundation
import CoreBluetooth
import SBJStructure
import SBJLocalization

/// A label can change independently of the Bluetooth service UUID.
@SBJStructure
public struct BLEServiceIdentity: CustomStringConvertible, Hashable {
	public let baseAddress: DeviceAddress
	public let name: String
	@SBJExclude
	@SBJExcludeFromStructuralEquivalence
	public let identifier: CBUUID
	let usesComposedAddresses: Bool

	public init(name: String) {
		self.init(baseAddress: DeviceAddress(), name: name)
	}

	public init(baseAddress: DeviceAddress, name: String) {
		self.init(baseAddress: baseAddress, identifier: Data(name.utf8), name: name)
	}

	/// Preserve the deployed four-byte prefix and twelve-byte namespace.
	public init(
		baseAddress: DeviceAddress,
		identifier: Data,
		name: String
	) {
		self.baseAddress = baseAddress
		self.name = name
		var bytes = baseAddress.pack()
		bytes.append(contentsOf: identifier.prefix(12))
		bytes.append(Data(repeating: 0, count: 16 - bytes.count))
		self.identifier = CBUUID(data: bytes)
		usesComposedAddresses = true
	}

	/// Use a known Bluetooth SIG service without parsing an arbitrary string.
	public init(standard: BLEStandardService) {
		self.init(identifier: CBUUID(data: BLEUUID.bytes(for: standard.rawValue)), name: standard.sbjCasePrimaryName)
	}

	public var standardService: BLEStandardService? {
		BLEUUID.assignedNumber(identifier.data).flatMap(BLEStandardService.init(rawValue:))
	}

	private static let standardServiceNomenclature = #SBJAutoNomenclature(summary: "Recognized Bluetooth SIG service; absent for unknown UUIDs.")

	public init(identifier: CBUUID, name: String) {
		self.baseAddress = DeviceAddress()
		self.name = name
		self.identifier = identifier
		usesComposedAddresses = false
	}

	public init?(identifier: String, name: String) {
		guard let uuid = BLEUUID.parse(identifier) else { return nil }
		self.init(identifier: uuid, name: name)
	}

	/// Canonical UUID text, independent of CoreBluetooth's short UUID spelling.
	public var serviceUUID: String { CBUUID(data: BLEUUID.canonical(identifier.data)).uuidString }
	private static let serviceUUIDNomenclature = #SBJAutoNomenclature(summary: "Canonical Bluetooth service identifier.")
	private static let baseAddressNomenclature = #SBJAutoNomenclature(summary: "Base address used by composed characteristic identities.")
	private static let nameNomenclature = #SBJAutoNomenclature(summary: "Human-readable service label, not its wire identity.")

	public func sbjStructuralEquals(_ other: Self) -> Bool {
		_sbjStructuralEquals(other) &&
			BLEUUID.canonical(identifier.data) == BLEUUID.canonical(other.identifier.data)
	}

	@SBJExclude
	public var description: String { name }

	public static func == (lhs: Self, rhs: Self) -> Bool {
		BLEUUID.canonical(lhs.identifier.data) == BLEUUID.canonical(rhs.identifier.data)
	}

	public func hash(into hasher: inout Hasher) {
		hasher.combine(BLEUUID.canonical(identifier.data))
	}

	func contains(_ identity: BLECharacteristicIdentity) -> Bool {
		BLEUUID.canonical(identifier.data) == identity.serviceBytes
	}

	public func characteristic(for address: DeviceAddress) -> BLECharacteristicIdentity {
		let bytes = address.pack() + BLEUUID.canonical(identifier.data).suffix(12)
		return BLECharacteristicIdentity(service: identifier.data, characteristic: bytes)
	}

	public func characteristic(_ standard: BLEStandardCharacteristic) -> BLECharacteristicIdentity {
		BLECharacteristicIdentity(service: identifier.data, characteristic: BLEUUID.bytes(for: standard.rawValue))
	}

	public func characteristic(identifier: CBUUID) -> BLECharacteristicIdentity {
		BLECharacteristicIdentity(service: self.identifier.data, characteristic: identifier.data)
	}

	public func characteristic(identifier: String) -> BLECharacteristicIdentity? {
		guard let uuid = BLEUUID.parse(identifier) else { return nil }
		return characteristic(identifier: uuid)
	}
}
