#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAppleAIProvider: SBJAIProvider {
    private let model: any LanguageModel
    private let fallback: @MainActor () -> SBJAIAvailability

    init(model: any LanguageModel, fallback: @escaping @MainActor () -> SBJAIAvailability) {
        self.model = model
        self.fallback = fallback
    }

    var availability: SBJAIAvailability {
        if let system = model as? SystemLanguageModel {
            switch system.availability {
            case .available: return .ready
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible: return .unsupported
                case .appleIntelligenceNotEnabled: return .disabled
                case .modelNotReady: return .unavailable
                @unknown default: return .unavailable
                }
            @unknown default: return .unavailable
            }
        }
        if let cloud = model as? PrivateCloudComputeLanguageModel {
            switch cloud.availability {
            case .available: return .ready
            case .unavailable(.deviceNotEligible): return .unsupported
            case .unavailable(.systemNotReady): return .unavailable
            default:
                let system = SBJAppleAIProvider(model: SystemLanguageModel.default, fallback: { .unavailable })
                return system.availability == .disabled ? .disabled : .unavailable
            }
        }
        return fallback()
    }

    func prepare() async throws { try await model.prepareAssistantModel() }
    func contextCapacity() async throws -> Int? { try await model.contextCapacity() }
    func tokenCount(for content: String) async throws -> Int? { try await model.tokenCount(for: content) }

    var supportsStructuralTools: Bool { true }

    func makeSession(instructions: String) async throws -> any SBJAIProviderSession {
        try await makeSession(configuration: .init(instructions: instructions, tools: []))
    }

    func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
        try Task.checkCancellation()
        let relay = SBJNativeToolRelay()
        let registered = try SBJNativeTools(definitions: configuration.tools, relay: relay)
        let guided = configuration.communication == .guided && !registered.isEmpty
        let nativeTools: [any Tool] = guided ? [] : registered
        let native = LanguageModelSession(model: model, tools: nativeTools, instructions: configuration.instructions)
        let decision = guided ? try SBJNativeGuidedDecision(definitions: configuration.tools) : nil
        return SBJAppleAIProviderSession(native: native, model: model, relay: relay, decision: decision,
                                         registeredToolNames: nativeTools.map { $0.name })
    }

    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration) async throws -> Int? {
        guard let instructions = try await model.tokenCount(for: Instructions { configuration.instructions }) else { return nil }
        if configuration.tools.isEmpty { return instructions }
        if configuration.communication == .guided {
            let decision = try SBJNativeGuidedDecision(definitions: configuration.tools)
            guard let count = try await (model as? any SBJLanguageModelMetrics)?.assistantTokenCount(for: decision.schema),
                  count >= 0, instructions >= 0, count <= Int.max - instructions else { return nil }
            return instructions + count
        }
        let tools = try SBJNativeTools(definitions: configuration.tools, relay: SBJNativeToolRelay())
        guard let count = try await model.tokenCount(for: tools) else { return nil }
        guard count >= 0, instructions >= 0, count <= Int.max - instructions else { return nil }
        return instructions + count
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJLanguageModel {
    @MainActor
    func makeAppleProvider() -> (any SBJAIProvider)? {
        switch self {
        case .system:
            return SBJAppleAIProvider(model: SystemLanguageModel.default, fallback: { .unavailable })
        case .privateCloudCompute:
            return SBJAppleAIProvider(model: PrivateCloudComputeLanguageModel(), fallback: { .unavailable })
        case .injected(let native):
            guard let model = native.instance as? any LanguageModel else { return nil }
            return SBJAppleAIProvider(model: model, fallback: native.availability)
        case .provider(let provider): return provider
        case .none, .resource: return nil
        }
    }
}
#endif
