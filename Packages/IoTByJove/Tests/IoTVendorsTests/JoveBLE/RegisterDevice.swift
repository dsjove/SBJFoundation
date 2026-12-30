import Foundation
import IoTByJove

@MainActor
final class RegisterDevice: BLECharacteristicAccess {
	struct Sent: Equatable {
		let data: Data
		let characteristic: DeviceAddress
	}

	private var observers: [UUID: (DeviceAddress, @MainActor (Data) -> Void)] = [:]
	private var reads: [DeviceAddress: Data] = [:]
	private(set) var sent: [Sent] = []
	var acceptsWrites = false

	func canWrite(_ address: DeviceAddress?) -> Bool { acceptsWrites && address != nil }

	func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	) {
		sent.append(.init(data: data, characteristic: value))
		confirmed?(.sentOnly)
	}

	func request(value: DeviceAddress) -> BLEReadRequestResult { .queued }

	func cachedValue(for value: DeviceAddress) -> Data? {
		reads[value]
	}

	func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		observers[id] = (characteristic, with)
		return DeviceSubscription { [weak self] in
			self?.observers.removeValue(forKey: id)
		}
	}

	func setRead(_ data: Data?, for characteristic: DeviceAddress) {
		reads[characteristic] = data
	}

	func emit(_ data: Data, on characteristic: DeviceAddress) {
		for observation in observers.values where observation.0 == characteristic {
			observation.1(data)
		}
	}
}
