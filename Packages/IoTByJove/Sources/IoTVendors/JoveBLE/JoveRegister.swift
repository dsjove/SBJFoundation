import Foundation
import IoTByJove
import Observation

/// A feedback register never writes during subscription, decoding or teardown.
@MainActor
@Observable
public final class JoveRegister<Value: IoTSerializable> {
	public let feedbackAddress: DeviceAddress
	public let controlAddress: DeviceAddress?
	public private(set) var reported: Value?
	@ObservationIgnored private weak var device: (any BLECharacteristicAccess)?
	@ObservationIgnored private var token: DeviceSubscription?
	private var active = true

	public init(
		device: any BLECharacteristicAccess,
		feedback: DeviceAddress,
		control: DeviceAddress? = nil
	) {
		self.device = device
		feedbackAddress = feedback
		controlAddress = control
		if let cached = device.cachedValue(for: feedback) { receive(cached) }
		token = device.sink(id: UUID(), to: feedback) { [weak self] in self?.receive($0) }
	}

	private func receive(_ data: Data) {
		var cursor = 0
		guard active, let value = try? Value(unpack: data, &cursor), cursor == data.count else { return }
		reported = value
	}

	public func send(_ value: Value, completion: @escaping @MainActor (BLEWriteResult) -> Void) {
		guard active, let device else { completion(.notSent(.disconnected)); return }
		guard let controlAddress else { completion(.notSent(.unsupported)); return }
		device.send(data: value.pack(), to: controlAddress, confirmed: completion)
	}

	public func invalidate() {
		active = false
		token?.cancel()
		token = nil
		reported = nil
	}
}
