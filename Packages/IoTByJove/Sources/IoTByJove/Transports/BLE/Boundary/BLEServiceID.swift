import CoreBluetooth
import Foundation

/// Copy the advertised identifier before leaving the CoreBluetooth owner.
struct BLEServiceID: Hashable, Sendable {
	let bytes: Data
	let composed: Bool

	static func == (lhs: Self, rhs: Self) -> Bool {
		BLEUUID.canonical(lhs.bytes) == BLEUUID.canonical(rhs.bytes)
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(BLEUUID.canonical(bytes))
	}

	@MainActor
	init(_ service: BLEServiceIdentity) {
		bytes = service.identifier.data
		composed = service.usesComposedAddresses
	}
}
