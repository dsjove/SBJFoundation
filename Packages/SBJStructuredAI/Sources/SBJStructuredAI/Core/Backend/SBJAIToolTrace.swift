import Foundation

/// Local, session-scoped execution journal. The lock protects all mutable state;
/// tool calls may run concurrently and may outlive an invalidated session.
final class SBJAIToolTrace: @unchecked Sendable {
    struct Entry: Sendable {
        let id: UUID
        let name: String
        let arguments: String
        let keyPath: [String]?
        let started: ContinuousClock.Instant
        var outcome: String?
        var duration: Duration?
    }

    private let lock = NSLock()
    private var entries: [Entry] = []

    var count: Int { lock.withLock { entries.count } }

    func reset() { lock.withLock { entries.removeAll() } }

    func begin(name: String, arguments: String, keyPath: [String]?) -> UUID {
        let id = UUID()
        lock.withLock {
            entries.append(.init(id: id, name: name, arguments: arguments, keyPath: keyPath, started: .now, outcome: nil, duration: nil))
        }
        return id
    }

    func finish(_ id: UUID, outcome: String) {
        lock.withLock {
            guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
            entries[index].outcome = outcome
            entries[index].duration = entries[index].started.duration(to: .now)
        }
    }

    func diagnostics(from offset: Int, attempt: Int) -> [String] {
        let selected = lock.withLock { Array(entries.dropFirst(offset)) }
        return ["Tool execution attempt \(attempt): \(selected.count) invocations"] + selected.enumerated().map { index, entry in
            "Tool execution attempt \(attempt).\(index + 1): \(entry.name)\nArguments: \(entry.arguments)\nOutcome: \(entry.outcome ?? "in progress")\nDuration: \(entry.duration.map { String(describing: $0) } ?? "pending")"
        }
    }

    func observations(attempt: Int) -> [SBJAIEvaluationToolCall] {
        lock.withLock {
            entries.map { entry in
                .init(attempt: attempt, name: entry.name, keyPath: entry.keyPath,
                      arguments: entry.arguments, outcome: entry.outcome,
                      seconds: entry.duration.map(SBJAIEvaluation.seconds))
            }
        }
    }

    @concurrent
    func record(name: String, arguments: String, keyPath: [String]? = nil, operation: @Sendable () async throws -> String) async throws -> String {
        let id = begin(name: name, arguments: arguments, keyPath: keyPath)
        do {
            let result = try await operation()
            finish(id, outcome: "returned: " + result)
            return result
        } catch {
            finish(id, outcome: error is CancellationError || Task.isCancelled ? "cancelled" : "threw: \(String(reflecting: error))")
            throw error
        }
    }
}
