import Foundation
import Collections

/// Main-actor facade. The central owns request ordering and deadlines.
/// Only response closures, observation and custom broadcaster calls live here.
@MainActor
public final class BLEUART {
	private let id = UUID()
	private let controlChar: DeviceAddress
	private let feedbackChar: DeviceAddress
	private let broadcaster: any BLECharacteristicAccess
	private let replies = AsyncStream<BLEUARTResult>.makeStream()
	private var sink: DeviceSubscription?
	private var callbacks: OrderedDictionary<UUID, @MainActor (BLEUARTOutcome) -> Void> = [:]
	private var endpoint: (port: BLECentralPort, key: BLEUARTKey)?
	private var customPort: BLECentralPort?

	public init(
		_ controlChar: DeviceAddress,
		_ feedbackChar: DeviceAddress,
		_ broadcaster: any BLECharacteristicAccess
	) {
		self.feedbackChar = feedbackChar
		self.controlChar = controlChar
		self.broadcaster = broadcaster
		Task { [weak self, stream = replies.stream] in
			for await result in stream {
				guard let self else { return }
				let callback = self.callbacks.removeValue(forKey: result.token)
				callback?(result.outcome)
			}
		}
	}

	isolated deinit {
		replies.continuation.finish()
		disconnect()
	}

	public func connect() {
		guard sink == nil else { return }
		let address = BLEAddress(feedbackChar)
		if let device = broadcaster as? BLEDevice, device.usesRadio {
			// The central consumes feedback before publishing it to observers.
			// Register interest once, without feeding those bytes back twice.
			sink = device.sink(id: id, to: feedbackChar, initialRead: .never) { _ in }
		} else {
			connectCustom(address)
		}
	}

	/// An injected BLECharacteristicAccess has no central of its own.
	/// Drive the same actor with a local session and forward only its writes.
	private func connectCustom(_ address: BLEAddress) {
		let port = BLECentralPort(transport: nil)
		let session = BLESessionID(peripheral: id)
		let key = BLEUARTKey(session: session, feedback: address)
		customPort = port
		endpoint = (port, key)
		let service = BLEServiceID(BLEServiceIdentity(name: "UART"))
		_ = port.submit(.command(.connect(session, service: service)))
		_ = port.submit(.event(.ready(session)))
		sink = broadcaster.sink(id: id, to: feedbackChar) { [weak port] bytes in
			_ = port?.submit(.event(.value(session, address, bytes)))
		}
		Task { [weak self, weak port, outputs = port.outputs] in
			for await output in outputs {
				guard let self, let port, self.customPort === port else { return }
				guard case .perform(.write(_, let write)) = output else { continue }
				// Custom broadcasters can deliver feedback synchronously during send.
				_ = port.submit(.submitted(session, write.id, write.mode))
				self.broadcaster.send(data: write.payload, to: self.controlChar, mode: write.mode) { [weak port] result in
					let outcome: BLEWriteOutcome
					switch result {
					case .notSent(let reason): outcome = .notSent(reason)
					case .error(let error): outcome = .failure(BLEFailure(error))
					case .sentOnly: outcome = .sentOnly
					case .responseReceived: outcome = .responseReceived
					}
					_ = port?.submit(.event(.writeFinished(session, id: write.id, outcome: outcome)))
				}
			}
		}
	}

	public func disconnect() {
		let subscription = sink
		sink = nil
		if let endpoint { _ = endpoint.port.submit(.uart(endpoint.key, .detach(id))) }
		endpoint = nil
		customPort?.finish()
		customPort = nil
		let pending = callbacks
		callbacks.removeAll()
		subscription?.cancel()
		for callback in pending.values { callback(.disconnected) }
	}

	public func call<T>(
		_ data: Data?,
		timeout: Int = 100,
		dropKey: String? = nil,
		_ parse: @escaping (Data) -> T?
	) async -> T? {
		let result = await exchange(data, timeout: timeout, dropKey: dropKey)
		guard case .response(let response) = result, !Task.isCancelled else { return nil }
		return parse(response)
	}

	/// With a submission timeout, the response window begins when the transport
	/// reports submission, rather than when the request becomes active. Both
	/// intervals are expressed in milliseconds; waiting queue time is separate.
	public func exchange(
		_ data: Data?,
		timeout: Int = 100,
		dropKey: String? = nil,
		expectation: BLEUARTExpectation = .feedback,
		submissionTimeout: Int? = nil
	) async -> BLEUARTOutcome {
		guard !Task.isCancelled else { return .cancelled }
		guard let data, !data.isEmpty else { return .invalidRequest }
		let write = BLEWrite(address: BLEAddress(controlChar), payload: data, mode: .withResponse)
		let token = write.id
		return await withTaskCancellationHandler {
			await withCheckedContinuation { continuation in
				enqueue(write, timeout: timeout, dropKey: dropKey, expectation: expectation, submissionTimeout: submissionTimeout) {
					continuation.resume(returning: $0)
				}
			}
		} onCancel: { [weak self] in
			Task { @MainActor in self?.cancel(token) }
		}
	}

	private func cancel(_ token: UUID) {
		guard let callback = callbacks.removeValue(forKey: token) else { return }
		if let endpoint { _ = endpoint.port.submit(.uart(endpoint.key, .cancel(token))) }
		callback(.cancelled)
	}

	public func call(
		_ data: Data?,
		timeout: Int = 100,
		dropKey: String? = nil,
		response: (@MainActor (Data?) -> Void)? = nil
	) {
		submit(data, timeout: timeout, dropKey: dropKey) { result in
			if case .response(let bytes) = result { response?(bytes) }
			else { response?(nil) }
		}
	}

	public func submit(
		_ data: Data?,
		timeout: Int = 100,
		dropKey: String? = nil,
		expectation: BLEUARTExpectation = .feedback,
		completion: (@MainActor (BLEUARTOutcome) -> Void)? = nil
	) {
		guard let data, !data.isEmpty else {
			completion?(.invalidRequest)
			return
		}
		let write = BLEWrite(address: BLEAddress(controlChar), payload: data, mode: .withResponse)
		enqueue(write, timeout: timeout, dropKey: dropKey, expectation: expectation, submissionTimeout: nil, response: completion)
	}

	private func enqueue(
		_ write: BLEWrite,
		timeout: Int,
		dropKey: String?,
		expectation: BLEUARTExpectation,
		submissionTimeout: Int?,
		response: (@MainActor (BLEUARTOutcome) -> Void)?
	) {
		if let device = broadcaster as? BLEDevice, device.usesRadio {
			endpoint = device.uartEndpoint(feedbackChar)
		}
		guard sink != nil, let endpoint else {
			response?(.unavailable)
			return
		}
		let request = BLEUARTRequest(
			owner: id,
			write: write,
			timeout: .milliseconds(max(1, timeout)),
			dropKey: dropKey,
			results: replies.continuation,
			expectation: expectation,
			submissionTimeout: submissionTimeout.map { .milliseconds(max(1, $0)) }
		)
		callbacks[write.id] = response
		if !endpoint.port.submit(.uart(endpoint.key, .enqueue(request))) {
			callbacks.removeValue(forKey: write.id)?(.unavailable)
		}
	}
}
