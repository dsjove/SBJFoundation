#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

/// Optional resource-loading capability for an app-owned model. No CoreAI dependency.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
public protocol SBJLanguageModelPreparing: LanguageModel {
    func prepareForAssistant() async throws
}

/// Optional native token metrics. Return nil where a provider cannot measure the input.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
public protocol SBJLanguageModelMetrics: LanguageModel {
    func assistantTokenCount(for text: String) async throws -> Int?
    func assistantTokenCount(for instructions: Instructions) async throws -> Int?
    func assistantTokenCount(for tools: [any Tool]) async throws -> Int?
    func assistantContextSize() async throws -> Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
public extension SBJLanguageModelMetrics {
    func assistantTokenCount(for text: String) async throws -> Int? { nil }
    func assistantTokenCount(for instructions: Instructions) async throws -> Int? { nil }
    func assistantTokenCount(for tools: [any Tool]) async throws -> Int? { nil }
    func assistantContextSize() async throws -> Int? { nil }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SystemLanguageModel: SBJLanguageModelMetrics {
    public func assistantTokenCount(for text: String) async throws -> Int? {
        let count: Int = try await tokenCount(for: text)
        return count
    }
    public func assistantTokenCount(for instructions: Instructions) async throws -> Int? {
        let count: Int = try await tokenCount(for: instructions)
        return count
    }
    public func assistantTokenCount(for tools: [any Tool]) async throws -> Int? {
        let count: Int = try await tokenCount(for: tools)
        return count
    }
    public func assistantContextSize() async throws -> Int? { contextSize }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension PrivateCloudComputeLanguageModel: SBJLanguageModelMetrics {
    public func assistantContextSize() async throws -> Int? { try await contextSize }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension LanguageModel {
    // Dispatch through an optional protocol, not a provider cast in the coordinator.
    func tokenCount(for text: String) async throws -> Int? {
        try await (self as? any SBJLanguageModelMetrics)?.assistantTokenCount(for: text)
    }
    func tokenCount(for instructions: Instructions) async throws -> Int? {
        try await (self as? any SBJLanguageModelMetrics)?.assistantTokenCount(for: instructions)
    }
    func tokenCount(for tools: [any Tool]) async throws -> Int? {
        try await (self as? any SBJLanguageModelMetrics)?.assistantTokenCount(for: tools)
    }
    func contextCapacity() async throws -> Int? {
        try await (self as? any SBJLanguageModelMetrics)?.assistantContextSize()
    }
    func prepareAssistantModel() async throws {
        try await (self as? any SBJLanguageModelPreparing)?.prepareForAssistant()
        try Task.checkCancellation()
    }

    var assistantProviderName: String {
        if self is SystemLanguageModel { return "Apple Intelligence" }
        if self is PrivateCloudComputeLanguageModel { return "Private Cloud Compute" }
        return "Custom Model"
    }

    @MainActor
    func assistantState(fallback: @MainActor () -> SBJAssistantState) -> SBJAssistantState {
        if let system = self as? SystemLanguageModel { return SBJAIAvailability.classify(system.availability) }
        if let cloud = self as? PrivateCloudComputeLanguageModel {
            switch cloud.availability {
            case .available: return .ready
            case .unavailable(.deviceNotEligible): return .unsupported
            case .unavailable(.systemNotReady): return .preparing
            default: return SBJAIAvailability.state == .disabled ? .disabled : .unknown
            }
        }
        return fallback()
    }

    @MainActor
    func assistantAvailabilityMessage(for state: SBJAssistantState) -> String? {
        if self is SystemLanguageModel || self is PrivateCloudComputeLanguageModel {
            return SBJAIAvailability.message(for: state)
        }
        return nil
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
public enum SBJLanguageModelLoadError: LocalizedError {
    case invalidResource(URL)
    case coreAILoaderUnavailable(URL)

    public var errorDescription: String? {
        switch self {
        case .invalidResource(let url): "Model resource directory not found: \(url.path)"
        case .coreAILoaderUnavailable(let url): "CoreAI URL loading is not linked: \(url.lastPathComponent). Supply an initialized model instead."
        }
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJLanguageModelSelection {
    @MainActor
    func resolve() async throws -> (any LanguageModel, @MainActor () -> SBJAssistantState)? {
        let instance: any LanguageModel
        let availability: @MainActor () -> SBJAssistantState
        switch self {
        case .noAI, .backend:
            return nil
        case .system:
            instance = SystemLanguageModel.default
            availability = { .unknown }
        case .privateCloudCompute:
            instance = PrivateCloudComputeLanguageModel()
            availability = { .unknown }
        case .injectedModel(let native):
            guard let supplied = native.instance as? any LanguageModel else { return nil }
            instance = supplied
            availability = native.availability
        case .url(let url):
            return try await Self.loadURL(url)
        }
        try await instance.prepareAssistantModel()
        return (instance, availability)
    }

    @MainActor
    private static func loadURL(_ url: URL) async throws -> (any LanguageModel, @MainActor () -> SBJAssistantState) {
        try Task.checkCancellation()
        var directory: ObjCBool = false
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path, isDirectory: &directory), directory.boolValue else {
            throw SBJLanguageModelLoadError.invalidResource(url)
        }
        // Once CoreAI can be linked, enable its import and these two stages:
        // let model = try await CoreAILanguageModel(resourcesAt: url, mode: .lazy)
        // try await model.load()
        // try Task.checkCancellation()
        // return (model, { .ready })
        throw SBJLanguageModelLoadError.coreAILoaderUnavailable(url)
    }
}
#endif
