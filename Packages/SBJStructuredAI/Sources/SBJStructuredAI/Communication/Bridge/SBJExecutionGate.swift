import Foundation

/// Serializes deterministic actor work across reentrant callbacks, not model
/// orchestration. Cancellation closes admission and wakes waiting callbacks.
@MainActor
final class SBJExecutionGate {
	private let isCurrent: @MainActor () -> Bool
	init(isCurrent: @escaping @MainActor () -> Bool) { self.isCurrent = isCurrent }
	private var active = true
	private var executing = false
	// Bounded by admitted tool calls. This is an execution critical section,
	// not an inference scheduler: clients may concurrently submit callbacks.
	private var waiters: [(id: UUID, continuation: CheckedContinuation<Void, Error>)] = []

	func finish() {
		active = false
		let pending = waiters
		waiters.removeAll()
		for waiter in pending { waiter.continuation.resume(throwing: CancellationError()) }
	}

	func checkActive() throws {
		try Task.checkCancellation()
		guard active, isCurrent() else { throw CancellationError() }
	}

	func acquire() async throws {
		try checkActive()
		if !executing {
			executing = true
			return
		}
		let id = UUID()
		try await withTaskCancellationHandler {
			try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
				if Task.isCancelled || !active || !isCurrent() {
					continuation.resume(throwing: CancellationError())
				} else {
					waiters.append((id, continuation))
				}
			}
		} onCancel: {
			Task { @MainActor in self.cancelWaiter(id) }
		}
	}

	private func cancelWaiter(_ id: UUID) {
		guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
		waiters.remove(at: index).continuation.resume(throwing: CancellationError())
	}

	func release() {
		guard active, isCurrent() else {
			executing = false
			finish()
			return
		}
		if waiters.isEmpty {
			executing = false
		} else {
			// Ownership is handed off before resumption; a later arrival
			// cannot overtake the waiting invocation or overlap accounting.
			waiters.removeFirst().continuation.resume()
		}
	}

}
