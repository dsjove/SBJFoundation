import Foundation

/// Compatibility is independent of live document revision. The model/provider
/// is fixed by the owning model lifecycle; catalog identity is supplied explicitly.
struct SBJSessionIdentity: Equatable {
    let configuration: SBJAIProviderSessionConfiguration
    let capabilities: SBJAIInstructions.Capabilities
    let catalogNamespace: String?
    let initialContextIdentity: String?
}

@MainActor
final class SBJSessionLifecycle {
    private let model: SBJModelLifecycle
    private var session: (any SBJAIProviderSession)?
    private var identity: SBJSessionIdentity?
    private var operation: UUID?
    private(set) var completedExchanges = 0

    init(model: SBJModelLifecycle) { self.model = model }

    func respond(to input: SBJAIModelInput, identity requested: SBJSessionIdentity,
                 history: [SBJAIModelInput.Message],
                 observe: @MainActor (SBJAIModelInput, Bool) -> Void,
                 observeProvider: @escaping @MainActor (SBJAIProviderObservation) -> Void) async throws -> SBJAIModelOutput {
        try await respond(to: input, identity: requested, history: history, observe: observe,
                          observeProvider: observeProvider, observeLifecycle: { _ in },
                          executeTool: { _ in throw SBJAIError.unsupportedModelInput })
    }

    func requiresReplacement(for requested: SBJSessionIdentity) -> Bool { session == nil || identity != requested }

    func contextTokens(matching requested: SBJSessionIdentity) async throws -> Int? {
        guard identity == requested, let session else { return nil }
        return try await session.contextTokens()
    }

    func respond(to input: SBJAIModelInput, identity requested: SBJSessionIdentity,
                 history: [SBJAIModelInput.Message],
                 observe: @MainActor (SBJAIModelInput, Bool) -> Void,
                 observeProvider: @escaping @MainActor (SBJAIProviderObservation) -> Void,
                 observeLifecycle: @MainActor (String) -> Void,
                 executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput {
        guard operation == nil else { throw SBJAIError.operationInProgress }
        let id = UUID()
        operation = id
        defer { if operation == id { operation = nil } }
        var stage = "session acquisition"
        do {
            let current: any SBJAIProviderSession
            let replacement: Bool
            if let session, identity == requested {
                current = session
                replacement = false
            } else {
                session = nil
                identity = nil
                completedExchanges = 0
                observeProvider(.progress(.preparingSession))
                stage = "session creation"
                observeLifecycle("Creating provider session.")
                current = try await model.makeSession(configuration: requested.configuration)
                try checkCurrent(id)
                stage = "session prewarm"
                observeLifecycle("Provider session created; prewarming.")
                try await current.prewarm()
                try checkCurrent(id)
                observeLifecycle("Provider session ready for inference.")
                session = current
                identity = requested
                replacement = true
            }
            guard model.availability == .ready else {
                throw SBJAIError.modelUnavailable(model.availability)
            }
            let delivered = replacement ? SBJAIModelInput(messages: history + input.messages) : input
            stage = "provider inference"
            observeProvider(.progress(input.isToolContinuation ? .waitingForModel : .thinking))
            observe(delivered, replacement)
            let output = try await current.respond(to: delivered, observe: observeProvider, executeTool: executeTool)
            try checkCurrent(id)
            completedExchanges += 1
            return output
        } catch {
            if operation == id {
                observeLifecycle("Failure during \(stage): \(String(reflecting: error))")
                invalidate()
            }
            throw error
        }
    }

    func invalidate() {
        operation = nil
        completedExchanges = 0
        session = nil
        identity = nil
    }

    private func checkCurrent(_ id: UUID) throws {
        try Task.checkCancellation()
        guard operation == id else { throw CancellationError() }
    }
}
