import Foundation

/// Owns the single in-flight preparation and the provider preparation state.
@MainActor
final class SBJAISessionPreparation {
    private(set) var task: Task<Void, Error>?
    private var id: UUID?
    private var modelIsPrepared: Bool

    init(modelIsPrepared: Bool) { self.modelIsPrepared = modelIsPrepared }

    func isCurrent(_ id: UUID) -> Bool { self.id == id }

    func start(_ operation: @escaping @MainActor (UUID) async throws -> Void) -> Task<Void, Error> {
        precondition(task == nil)
        let id = UUID()
        self.id = id
        let task = Task<Void, Error> { @MainActor [weak self] in
            guard let self else { throw CancellationError() }
            defer {
                if self.isCurrent(id) {
                    self.task = nil
                    self.id = nil
                }
            }
            try Task.checkCancellation()
            try await operation(id)
            try Task.checkCancellation()
            guard self.isCurrent(id) else { throw CancellationError() }
        }
        self.task = task
        return task
    }

    func prepareModel(using backend: any SBJAIBackend, id: UUID) async throws {
        if !modelIsPrepared {
            try await backend.prepare()
            try Task.checkCancellation()
            guard isCurrent(id) else { throw CancellationError() }
            modelIsPrepared = true
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        id = nil
    }
}
