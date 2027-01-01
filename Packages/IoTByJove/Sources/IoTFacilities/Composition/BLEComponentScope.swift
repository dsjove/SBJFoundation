import Foundation
import IoTByJove
import Observation

/// Build one generation of components before connecting. Cleanup belongs to
/// the component factory and runs once, in reverse registration order.
@MainActor
@Observable
public final class BLEComponentScope {
	public let device: BLEDevice
	let id = UUID()
	@ObservationIgnored private var cleanup: [@MainActor () -> Void] = []
	public private(set) var isActive = true

	init(device: BLEDevice) { self.device = device }

	/// Own an explicitly created component and its teardown in this generation.
	public func own<Value>(
		_ value: Value,
		invalidate: @escaping @MainActor (Value) -> Void
	) -> Value {
		onRelease { invalidate(value) }
		return value
	}

	public func onRelease(_ action: @escaping @MainActor () -> Void) {
		if isActive { cleanup.append(action) } else { action() }
	}

	/// Device-owned readiness, not a view appearance or a discovery callback.
	/// The callback runs again if the device loses and rediscovers its service.
	public func onConnection(_ action: @escaping @MainActor (ConnectionState) -> Void) {
		let token = device.observeConnection { [weak self] state in
			guard self?.isActive == true else { return }
			action(state)
		}
		onRelease { token.cancel() }
	}

	func release() {
		guard isActive else { return }
		isActive = false
		let actions = cleanup.reversed()
		cleanup.removeAll()
		for action in actions { action() }
	}
}
