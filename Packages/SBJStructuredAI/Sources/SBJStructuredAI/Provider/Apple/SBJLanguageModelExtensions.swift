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
    func assistantTokenCount(for schema: GenerationSchema) async throws -> Int?
    func assistantContextSize() async throws -> Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
public extension SBJLanguageModelMetrics {
    func assistantTokenCount(for text: String) async throws -> Int? { nil }
    func assistantTokenCount(for instructions: Instructions) async throws -> Int? { nil }
    func assistantTokenCount(for tools: [any Tool]) async throws -> Int? { nil }
    func assistantTokenCount(for schema: GenerationSchema) async throws -> Int? { nil }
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
    public func assistantTokenCount(for schema: GenerationSchema) async throws -> Int? {
        let count: Int = try await tokenCount(for: schema)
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

}
#endif
