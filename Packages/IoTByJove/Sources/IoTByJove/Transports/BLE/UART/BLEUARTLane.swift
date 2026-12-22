import Foundation
import SBJStructure

/// An untagged feedback characteristic can serve only one request at a time,
/// even when two callers have separate BLEUART objects.
struct BLEUARTKey: Hashable, Sendable {
	let session: BLESessionID
	let feedback: BLEAddress
}

/// Matching runs synchronously on the BLE central. Keep predicates short and pure.
public enum BLEUARTExpectation: Sendable {
	case feedback
	case matching(@Sendable (Data) -> Bool)
	case writeOnly
}

@SBJStructure
public enum BLEUARTFailure: Equatable, Sendable {
	case notSent(BLEWriteResult.NotSentReason)
	case transport(domain: String, code: Int)
	case notification(BLENotificationState.Failure)
	case submissionTimedOut
	case value(BLEValueFailure)
}

@SBJStructure(hasContent: false)
public enum BLEUARTOutcome: Equatable, Sendable {
	case response(Data)
	case sent
	case acknowledged
	case invalidRequest
	case cancelled
	case replaced
	case disconnected
	case unavailable
	case timedOut
	case writeFailed(BLEUARTFailure)
	case overloaded
}

struct BLEUARTResult: Sendable {
	let token: UUID
	let outcome: BLEUARTOutcome
}

struct BLEUARTRequest: Sendable {
	let owner: UUID
	let write: BLEWrite
	let timeout: Duration
	let dropKey: String?
	let results: AsyncStream<BLEUARTResult>.Continuation

	let expectation: BLEUARTExpectation
	let submissionTimeout: Duration?

	func complete(_ outcome: BLEUARTOutcome) {
		results.yield(BLEUARTResult(token: write.id, outcome: outcome))
	}
}

enum BLEUARTAction: Sendable {
	case enqueue(BLEUARTRequest)
	case cancel(UUID)
	case detach(UUID)
	case deadline(UUID)
	case submissionDeadline(UUID)
	case drained(UUID)
	case feedback(Data)
	case sent(UUID)
	case acknowledged(UUID)
	case failed(UUID, BLEUARTFailure)
	case activation(BLENotificationState)
}

/// Synchronous transitions owned by BLECentral. One timer per active lane.
/// Timer tasks only enqueue events. They never access the lane or the radio.
final class BLEUARTLane {
	static let capacity = 64
	private let key: BLEUARTKey
	private let input: AsyncStream<BLECentralInput>.Continuation
	private var active: BLEUARTRequest?
	private var awaitingActivation = false
	private(set) var submitted = false
	var notification: BLENotificationState?

	func markSubmitted(_ token: UUID) {
		guard let active, active.write.id == token, !submitted else { return }
		submitted = true
		if active.submissionTimeout != nil {
			arm(.deadline(token), after: active.timeout)
		}
	}

	var acceptsFeedback: Bool { submitted || draining != nil }

	var expectsFeedback: Bool {
		guard let active else { return false }
		if case .writeOnly = active.expectation { return false }
		return true
	}
	private var waiting: [BLEUARTRequest] = []
	private var draining: UUID?
	private var timer: Task<Void, Never>?

	init(key: BLEUARTKey, input: AsyncStream<BLECentralInput>.Continuation) {
		self.key = key
		self.input = input
	}

	var currentWrite: BLEWrite? { active?.write }
	var idle: Bool { active == nil && draining == nil && waiting.isEmpty }

	func advance(_ action: BLEUARTAction) -> BLEWrite? {
		switch action {
		case .enqueue(let request):
			if let dropKey = request.dropKey,
				let index = waiting.firstIndex(where: { $0.owner == request.owner && $0.dropKey == dropKey }) {
				let replaced = waiting[index]
				waiting[index] = request
				replaced.complete(.replaced)
			} else if waiting.count >= Self.capacity {
				request.complete(.overloaded)
			} else {
				waiting.append(request)
			}
		case .cancel(let token):
			if active?.write.id == token {
				drain(.cancelled)
			} else if let index = waiting.firstIndex(where: { $0.write.id == token }) {
				waiting.remove(at: index).complete(.cancelled)
			}
		case .detach(let owner):
			if active?.owner == owner { drain(.disconnected) }
			let removed = waiting.filter { $0.owner == owner }
			waiting.removeAll { $0.owner == owner }
			for request in removed { request.complete(.disconnected) }
		case .submissionDeadline(let token):
			guard active?.write.id == token, !submitted else { return nil }
			drain(.writeFailed(.submissionTimedOut))
		case .deadline(let token):
			guard active?.write.id == token else { return nil }
			drain(.timedOut)
		case .drained(let token):
			guard draining == token else { return nil }
			draining = nil
		case .feedback(let bytes):
			guard !bytes.isEmpty else { return nil }
			if draining != nil {
				draining = nil
			} else if let active {
				switch active.expectation {
				case .feedback: break
				case .matching(let accepts):
					guard accepts(bytes) else {
						BLEUARTTrace.record("Ignored feedback for \(active.write.id): \(BLEUARTTrace.hex(bytes))")
						return nil
					}
				case .writeOnly: return nil
				}
				finish(.response(bytes))
			}
		case .sent(let token), .acknowledged(let token):
			guard let active, active.write.id == token,
				case .writeOnly = active.expectation else { return nil }
			if case .sent = action { finish(.sent) } else { finish(.acknowledged) }
		case .activation(let state):
			notification = state
			guard awaitingActivation, let active else { return nil }
			switch state {
			case .active:
				awaitingActivation = false
				return active.write
			case .failed(let reason): finish(.writeFailed(.notification(reason)))
			case .inactive: finish(.unavailable)
			case .enabling, .disabling: return nil
			}
		case .failed(let token, let failure):
			guard active?.write.id == token else { return nil }
			finish(.writeFailed(failure))
		}
		guard active == nil, draining == nil else { return nil }
		timer?.cancel()
		timer = nil
		while !waiting.isEmpty {
			let next = waiting.removeFirst()
			active = next
			if expectsFeedback, let notification {
				switch notification {
				case .failed(let reason):
					finish(.writeFailed(.notification(reason)))
					continue
				case .inactive:
					finish(.unavailable)
					continue
				case .enabling, .disabling: awaitingActivation = true
				case .active: break
				}
			}
			if let submissionTimeout = next.submissionTimeout {
				arm(.submissionDeadline(next.write.id), after: submissionTimeout)
			} else {
				arm(.deadline(next.write.id), after: next.timeout)
			}
			return awaitingActivation ? nil : next.write
		}
		return nil
	}

	private func finish(_ outcome: BLEUARTOutcome) {
		let request = active
		active = nil
		awaitingActivation = false
		submitted = false
		request?.complete(outcome)
	}

	private func drain(_ outcome: BLEUARTOutcome) {
		guard let request = active else { return }
		if awaitingActivation {
			finish(outcome)
			return
		}
		draining = request.write.id
		finish(outcome)
		// No transaction ID on the wire. Absorb one delayed reply, or resume
		// after a bounded grace interval if the peripheral remains silent.
		arm(.drained(request.write.id), after: min(request.timeout, .milliseconds(100)))
	}

	private func arm(_ action: BLEUARTAction, after interval: Duration) {
		timer?.cancel()
		let deadline = ContinuousClock.now.advanced(by: interval)
		timer = Task { [input, key] in
			do {
				try await Task.sleep(until: deadline, clock: .continuous)
				input.yield(.uart(key, action))
			} catch {
				// A response or session transition cancelled this deadline.
			}
		}
	}

	func close(_ outcome: BLEUARTOutcome) {
		timer?.cancel()
		timer = nil
		draining = nil
		finish(outcome)
		let queued = waiting
		waiting.removeAll()
		for request in queued { request.complete(outcome) }
	}
}
