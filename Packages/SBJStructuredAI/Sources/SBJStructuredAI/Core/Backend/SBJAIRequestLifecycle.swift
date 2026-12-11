import Foundation
import Observation

/// Owns request identity and cancellation. A stale task cannot finish a newer turn.
@MainActor
@Observable
final class SBJAIRequestLifecycle {
    private(set) var isResponding = false
    private(set) var turnID = UUID()
    private(set) var generation = 0
    @ObservationIgnored private var task: Task<Void, Never>?

    func resetTurnIdentity() { turnID = UUID() }

    func begin() -> Int {
        precondition(!isResponding)
        generation += 1
        resetTurnIdentity()
        isResponding = true
        return generation
    }

    func run(_ request: Int, operation: @escaping @MainActor () async -> Void) {
        precondition(generation == request && isResponding && task == nil)
        task = Task { @MainActor in
            await operation()
        }
    }

    func finish(_ request: Int) {
        guard generation == request else { return }
        isResponding = false
        task = nil
    }

    func cancel() {
        generation += 1
        task?.cancel()
        task = nil
        isResponding = false
    }
}
