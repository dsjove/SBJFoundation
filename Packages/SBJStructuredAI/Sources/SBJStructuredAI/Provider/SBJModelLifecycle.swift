import Foundation

/// Owns model selection and the single in-flight preparation. No document access.
@MainActor
final class SBJModelLifecycle {
    private let configuration: SBJAIConfiguration
    private let provider: (any SBJAIProvider)?
    private(set) var prepared = false
    private var preparation: Task<Void, Error>?

    init(configuration: SBJAIConfiguration) {
        self.configuration = configuration
        provider = configuration.isEnabled ? configuration.model.makeProvider() : nil
    }

    var supportsStructuralTools: Bool { provider?.supportsStructuralTools == true }

    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration) async throws -> Int? {
        try await prepare()
        return try await provider?.sessionTokenCount(for: configuration)
    }

    var availability: SBJAIAvailability {
        guard configuration.isEnabled else { return .disabled }
        if case .none = configuration.model { return .disabled }
        return provider?.availability ?? .unsupported
    }

    func prepare() async throws {
        try Task.checkCancellation()
        if configuration.isEnabled, case .resource = configuration.model {
            // CoreAI requires OS 27 targets; keep URL loading disabled until
            // dependency resolution permits our earlier deployment targets.
            // Future: CoreAILanguageModel(resourcesAt: url, mode: .lazy), then load().
            throw SBJAIError.resourceLoadingNotSupported
        }
        guard let provider, availability == .ready else {
            throw SBJAIError.modelUnavailable(availability)
        }
        if prepared { return }
        let task: Task<Void, Error>
        if let preparation {
            task = preparation
        } else {
            task = Task { @MainActor [self] in
                defer { preparation = nil }
                try Task.checkCancellation()
                try await provider.prepare()
                try Task.checkCancellation()
                prepared = true
            }
            preparation = task
        }
        try await task.value
        try Task.checkCancellation()
    }

    func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
        guard !configuration.instructions.isEmpty else { throw SBJAIError.missingInstructions }
        try await prepare()
        guard let provider, availability == .ready else {
            throw SBJAIError.modelUnavailable(availability)
        }
        let session = try await provider.makeSession(configuration: configuration)
        try Task.checkCancellation()
        return session
    }

    func contextCapacity() async throws -> Int? {
        try await prepare()
        return try await provider?.contextCapacity()
    }

    func tokenCount(for content: String) async throws -> Int? {
        try await prepare()
        return try await provider?.tokenCount(for: content)
    }

    func optionalTokenCount(for content: String) async throws -> Int? {
        do { return try await tokenCount(for: content).flatMap { $0 >= 0 ? $0 : nil } }
        catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return nil }
    }

    func optionalSessionTokenCount(for configuration: SBJAIProviderSessionConfiguration) async throws -> Int? {
        do { return try await sessionTokenCount(for: configuration).flatMap { $0 >= 0 ? $0 : nil } }
        catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return nil }
    }

    func optionalContextCapacity() async throws -> Int? {
        do { return try await contextCapacity().flatMap { $0 > 0 ? $0 : nil } }
        catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return nil }
    }

    func cancelPreparation() {
        // Retain the task until it actually unwinds: a second load must not race it.
        preparation?.cancel()
    }
}

private extension SBJLanguageModel {
    @MainActor
    func makeProvider() -> (any SBJAIProvider)? {
        if case .provider(let provider) = self { return provider }
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            return makeAppleProvider()
        }
        #endif
        return nil
    }
}
