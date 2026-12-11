import Foundation

/// Owns the suspended native mutation receipt until review completes or is cancelled.
@MainActor
final class SBJAIMutationWaiter {
    private var pending: (id: UUID, continuation: CheckedContinuation<String, any Error>)?

    func install(id: UUID, continuation: CheckedContinuation<String, any Error>) {
        precondition(pending == nil)
        pending = (id, continuation)
    }

    func matches(_ id: UUID) -> Bool { pending?.id == id }

    func finish(_ result: Result<String, any Error>) {
        guard let pending else { return }
        self.pending = nil
        pending.continuation.resume(with: result)
    }
}
