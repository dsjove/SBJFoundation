/// Lightweight cancellation token for a device observation.
@MainActor
public final class DeviceSubscription {
	private var cancellation: (@MainActor () -> Void)?

	public init(cancellation: @escaping @MainActor () -> Void) {
		self.cancellation = cancellation
	}

	public func cancel() {
		let cancellation = cancellation
		self.cancellation = nil
		cancellation?()
	}

	isolated deinit {
		cancel()
	}
}
