import Dispatch
import Foundation
import Collections

/// Constructed, used and released on the central executor. The callback
/// submits immutable snapshots through the same FIFO as client commands.
protocol BLETransport: AnyObject {
	func perform(_ command: BLECommand)
	func discardWaitingWrite(_ write: BLEWrite, in session: BLESessionID)
	func shutdown()
}

typealias BLETransportFactory = @Sendable (
	DispatchSerialQueue, AsyncStream<BLECentralInput>.Continuation
) -> any BLETransport

/// One ordered input for submissions and delegate events. Exactly one consumer
/// routes the outputs. No task is created per command or callback.
final class BLECentralPort: Sendable {
	private let input: AsyncStream<BLECentralInput>.Continuation
	let outputs: AsyncStream<BLECentralOutput>

	init(transport: BLETransportFactory?) {
		let ingress = AsyncStream<BLECentralInput>.makeStream()
		let egress = AsyncStream<BLECentralOutput>.makeStream()
		input = ingress.continuation
		outputs = egress.stream
		let sender = ingress.continuation
		egress.continuation.onTermination = { _ in sender.finish() }
		let central = BLECentral(output: egress.continuation)
		Task { [stream = ingress.stream] in
			await central.run(stream, factory: transport, sender: sender)
		}
	}

	/// Success means queued, independent of readiness or delivery.
	func submit(_ message: BLECentralInput) -> Bool {
		if case .enqueued = input.yield(message) { return true }
		return false
	}

	/// Drain accepted inputs, then release active sessions and close the output.
	func finish() {
		input.finish()
	}

	deinit {
		input.finish()
	}
}

/// Only this actor mutates connection and write bookkeeping. A complete
/// transition runs synchronously between successive input suspensions.
private actor BLECentral {
	private nonisolated let queue = DispatchSerialQueue(label: "IoTByJove.BLECentral")

	nonisolated var unownedExecutor: UnownedSerialExecutor {
		queue.asUnownedSerialExecutor()
	}

	private enum Phase {
		case connecting
		case invalidated
		case ready
		case disconnecting
	}

	private struct Session {
		let id: BLESessionID
		var phase = Phase.connecting
		var pending = OrderedSet<UUID>()
		var notifications: [BLEAddress: BLENotificationState] = [:]
		var deadlines: [UUID: Task<Void, Never>] = [:]
		var uartWrites: [UUID: BLEUARTKey] = [:]
	}

	private let output: AsyncStream<BLECentralOutput>.Continuation
	private var scan: (id: BLEScanID, services: [BLEServiceID])?
	private var sessions: [UUID: Session] = [:]

	init(output: AsyncStream<BLECentralOutput>.Continuation) {
		self.output = output
	}

	private var lanes: [BLEUARTKey: BLEUARTLane] = [:]
	private var ingress: AsyncStream<BLECentralInput>.Continuation?
	private var transport: (any BLETransport)?

	func run(
		_ stream: AsyncStream<BLECentralInput>,
		factory: BLETransportFactory?,
		sender: AsyncStream<BLECentralInput>.Continuation
	) async {
		dispatchPrecondition(condition: .onQueue(queue))
		ingress = sender
		transport = factory?(queue, sender)
		for await message in stream {
			dispatchPrecondition(condition: .onQueue(queue))
			switch message {
			case .submitted(let id, let token, let mode):
				submitted(id, token: token, mode: mode)
			case .expired(let id, let token):
				guard sessions[id.peripheral]?.id == id,
					sessions[id.peripheral]?.deadlines[token] != nil else { continue }
				receive(.writeFinished(id, id: token, outcome: .timedOut))
			case .uart(let key, let action): advance(key, action)
			case .command(let command): accept(command)
			case .event(let event): receive(event)
			}
		}
		if let scan { perform(.stopScan(scan.id)) }
		for session in sessions.values {
			if session.phase != .disconnecting {
				perform(.disconnect(session.id))
			}
			interrupt(session)
		}
		sessions.removeAll()
		ingress = nil
		transport?.shutdown()
		transport = nil
		output.finish()
	}

	/// Keep the peripheral FIFO slot until the actual callback, even after expiry.
	private func submitted(
		_ id: BLESessionID,
		token: UUID,
		mode: BLEWriteMode
	) {
		guard sessions[id.peripheral]?.id == id,
			sessions[id.peripheral]?.pending.contains(token) == true else { return }
		if let key = sessions[id.peripheral]?.uartWrites[token] {
			lanes[key]?.markSubmitted(token)
			return
		}
		guard mode == .withResponse, let ingress,
			sessions[id.peripheral]?.deadlines[token] == nil else { return }
		let deadline = ContinuousClock.now.advanced(by: .seconds(30))
		sessions[id.peripheral]?.deadlines[token] = Task {
			do {
				try await Task.sleep(until: deadline, clock: .continuous)
				ingress.yield(.expired(id, token))
			} catch { return }
		}
	}

	private func accept(_ command: BLECommand) {
		if let rejection = validateAndRecord(command) {
			output.yield(.rejected(command, rejection))
		} else {
			perform(command)
		}
	}

	private func perform(_ command: BLECommand) {
		guard let transport else {
			output.yield(.perform(command))
			return
		}
		transport.perform(command)
	}

	private func validateAndRecord(_ command: BLECommand) -> BLECentralOutput.Rejection? {
		switch command {
		case .startScan(let id, let services):
			guard scan == nil else { return .alreadyActive }
			scan = (id, services)
		case .stopScan(let id):
			guard scan?.id == id else { return .stale }
			scan = nil
		case .connect(let id, _):
			guard sessions[id.peripheral] == nil else { return .alreadyActive }
			sessions[id.peripheral] = Session(id: id)
		case .rediscover(let id):
			guard sessions[id.peripheral]?.id == id else { return .stale }
			guard sessions[id.peripheral]?.phase == .invalidated else { return .notReady }
			sessions[id.peripheral]?.phase = .connecting
		case .disconnect(let id):
			guard sessions[id.peripheral]?.id == id else { return .stale }
			guard sessions[id.peripheral]?.phase != .disconnecting else { return .alreadyActive }
			sessions[id.peripheral]?.phase = .disconnecting
			closeLanes(id, outcome: .disconnected)
		case .read(let id, _), .notifications(let id, _, _), .write(let id, _):
			guard sessions[id.peripheral]?.id == id else { return .stale }
			guard sessions[id.peripheral]?.phase == .ready else { return .notReady }
			if case .notifications(_, let address, let policy) = command {
				if policy == nil {
					sessions[id.peripheral]?.notifications[address] = .disabling
				} else if sessions[id.peripheral]?.notifications[address] != .active {
					sessions[id.peripheral]?.notifications[address] = .enabling
				}
			}
			if case .write(_, let write) = command {
				guard sessions[id.peripheral]?.pending.append(write.id).inserted == true else {
					return .duplicateWrite
				}
			}
		}
		return nil
	}

	private func receive(_ event: BLEEvent) {
		switch event {
		case .radio: break
		case .discovered(let id, _, let service, _, _):
			guard let scan, scan.id == id,
				scan.services.isEmpty || scan.services.contains(service) else { return }
		case .nameChanged(let id, _):
			guard sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.phase != .disconnecting else { return }
		case .progress(let id, _):
			guard sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.phase == .connecting else { return }
		case .ready(let id, _):
			guard sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.phase == .connecting else { return }
			sessions[id.peripheral]?.phase = .ready
		case .ended(let id, _):
			guard sessions[id.peripheral]?.id == id,
				let session = sessions.removeValue(forKey: id.peripheral) else { return }
			interrupt(session)
		case .invalidated(let id, _):
			guard sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.phase == .ready else { return }
			// Wait for the facade to retire its old routes before accepting new work.
			sessions[id.peripheral]?.phase = .invalidated
			closeLanes(id, outcome: .unavailable)
			guard let session = sessions[id.peripheral] else { return }
			for timer in session.deadlines.values { timer.cancel() }
			sessions[id.peripheral]?.deadlines.removeAll()
			sessions[id.peripheral]?.notifications.removeAll()
			sessions[id.peripheral]?.pending.removeAll()
			sessions[id.peripheral]?.uartWrites.removeAll()
			output.yield(.publish(event))
			for token in session.pending where session.uartWrites[token] == nil {
				output.yield(.publish(.writeFinished(id, id: token, outcome: .notSent(.characteristicUnavailable))))
			}
			return
		case .valueFailed(let id, _, _), .value(let id, _, _), .notificationState(let id, _, _):
			guard sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.phase == .ready else { return }
		case .writeFinished(let id, let writeID, _):
			guard sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.pending.remove(writeID) != nil else { return }
			sessions[id.peripheral]?.deadlines.removeValue(forKey: writeID)?.cancel()
		}
		switch event {
		case .notificationState(let id, let address, let state):
			sessions[id.peripheral]?.notifications[address] = state
			advance(BLEUARTKey(session: id, feedback: address), .activation(state))
		case .valueFailed(let id, let address, let failure):
			let key = BLEUARTKey(session: id, feedback: address)
			if let lane = lanes[key], lane.submitted, lane.expectsFeedback, let write = lane.currentWrite {
				advance(key, .failed(write.id, .value(failure)))
			}
		case .value(let id, let address, let data):
			let key = BLEUARTKey(session: id, feedback: address)
			BLEUARTTrace.record("RX \(id.peripheral) \(BLEUARTTrace.hex(address.bytes)): \(BLEUARTTrace.hex(data)); eligible=\(lanes[key]?.acceptsFeedback == true)")
			if lanes[key]?.acceptsFeedback == true { advance(key, .feedback(data)) }
		case .writeFinished(let id, let token, let outcome):
			if let key = sessions[id.peripheral]?.uartWrites.removeValue(forKey: token) {
				switch outcome {
				case .failure(let error): advance(key, .failed(token, .transport(domain: error.domain, code: error.code)))
				case .notSent(let reason): advance(key, .failed(token, .notSent(reason)))
				case .timedOut: advance(key, .deadline(token))
				case .interrupted: advance(key, .failed(token, .notSent(.disconnected)))
				case .sentOnly: advance(key, .sent(token))
				case .responseReceived: advance(key, .acknowledged(token))
				}
				return
			}
		default:
			break
		}
		output.yield(.publish(event))
	}

	private func advance(_ key: BLEUARTKey, _ action: BLEUARTAction) {
		let id = key.session
		if case .enqueue(let request) = action {
			guard let ingress, sessions[id.peripheral]?.id == id,
				sessions[id.peripheral]?.phase == .ready else {
				request.complete(.unavailable)
				return
			}
			if lanes[key] == nil {
				lanes[key] = BLEUARTLane(key: key, input: ingress)
			}
			lanes[key]?.notification = sessions[id.peripheral]?.notifications[key.feedback]
		}
		guard let lane = lanes[key] else { return }
		let previous = lane.currentWrite
		let next = lane.advance(action)
		if let previous, previous.id != lane.currentWrite?.id {
			// A reply or deadline may precede the transport callback.
			sessions[id.peripheral]?.pending.remove(previous.id)
			sessions[id.peripheral]?.uartWrites.removeValue(forKey: previous.id)
			transport?.discardWaitingWrite(previous, in: id)
		}
		if let write = next {
			sessions[id.peripheral]?.uartWrites[write.id] = key
			accept(.write(id, write))
		}
		if lane.idle { lanes.removeValue(forKey: key) }
	}

	private func closeLanes(_ id: BLESessionID, outcome: BLEUARTOutcome) {
		for key in lanes.keys.filter({ $0.session == id }) {
			guard let lane = lanes.removeValue(forKey: key) else { continue }
			if let write = lane.currentWrite, sessions[id.peripheral]?.id == id {
				sessions[id.peripheral]?.pending.remove(write.id)
				sessions[id.peripheral]?.uartWrites.removeValue(forKey: write.id)
				transport?.discardWaitingWrite(write, in: id)
			}
			lane.close(outcome)
		}
	}

	private func interrupt(_ session: Session) {
		for timer in session.deadlines.values { timer.cancel() }
		closeLanes(session.id, outcome: .disconnected)
		for id in session.pending where session.uartWrites[id] == nil {
			output.yield(.publish(.writeFinished(session.id, id: id, outcome: .interrupted)))
		}
	}
}
