import Foundation

/// One caller completion, independent of the lifetime of the provider task.
/// Actor isolation serializes timeout, cancellation and normal completion.
@MainActor
final class SBJTurnCompletion {
    private var result: Result<SBJAIModelOutput, Error>?
    private var waiter: CheckedContinuation<SBJAIModelOutput, Error>?

    var isFinished: Bool { result != nil }

    func wait() async throws -> SBJAIModelOutput {
        if let result { return try result.get() }
        return try await withCheckedThrowingContinuation { waiter = $0 }
    }

    func finish(_ result: Result<SBJAIModelOutput, Error>) {
        guard self.result == nil else { return }
        self.result = result
        let continuation = waiter
        waiter = nil
        continuation?.resume(with: result)
    }
}
