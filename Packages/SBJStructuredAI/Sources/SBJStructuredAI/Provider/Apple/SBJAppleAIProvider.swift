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

    func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
        try Task.checkCancellation()
        let relay = SBJNativeToolRelay()
        let registered = try SBJNativeTools(definitions: configuration.tools, relay: relay)
        let guided = configuration.communication == .guided && !registered.isEmpty
		// Apple inserts native tool definitions into the session context.
		// Keep tools relevant to the exposed capability set and measure the
		// actual registration. A small count is not enough if argument schemas
		// are complex. Guided mode is our own constrained decision strategy,
		// so do not also register autonomous tools.
		// https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window
        let nativeTools: [any Tool] = guided ? [] : registered
        let native = LanguageModelSession(model: model, tools: nativeTools, instructions: configuration.instructions)
        let decision = guided ? try SBJNativeGuidedDecision(definitions: configuration.tools) : nil
		return SBJAppleAIProviderSession(
			native: native,
			model: model,
			relay: relay,
			decision: decision,
			streamsResponses: configuration.streamsResponses,
			maximumResponseTokens: configuration.maximumResponseTokens,
			maximumGuidedCorrectionAttempts: configuration.maximumGuidedCorrectionAttempts
		)
    }

    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
                           observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int? {
        let registered = try SBJNativeTools(definitions: configuration.tools, relay: SBJNativeToolRelay())
        let guided = configuration.communication == .guided && !registered.isEmpty
        let nativeTools: [any Tool] = guided ? [] : registered
        let decision = guided ? try SBJNativeGuidedDecision(definitions: configuration.tools) : nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        observe(.preparedPayload("Prepared Apple native registration (not a created session): " +
            (nativeTools.isEmpty ? "no native tools" : nativeTools.map { $0.name }.joined(separator: ", "))))
        for tool in nativeTools {
            let schema = tool.parameters
            let parameters = (try? encoder.encode(schema)).map { String(decoding: $0, as: UTF8.self) } ?? schema.debugDescription
            observe(.preparedContent(name: "Apple native tool \(tool.name) description", text: tool.description))
            observe(.preparedContent(name: "Apple native tool \(tool.name) parameters", text: parameters))
        }
        if let decision { observe(.preparedContent(name: "Prepared Apple guided generation schema", text: decision.auditDescription)) }
        observe(.resourceMeasurement(name: "nativeToolCount", value: nativeTools.count))

        func measure(_ name: String, operation: @MainActor () async throws -> Int?) async throws -> Int? {
            do {
                let count = try await operation().flatMap { $0 >= 0 ? $0 : nil }
                try Task.checkCancellation()
                observe(.resourceMeasurement(name: name, value: count))
                return count
            } catch {
                try Task.checkCancellation()
                if error is CancellationError { throw error }
                observe(.resourceMeasurement(name: name, value: nil))
                observe(.measurementFailure(name: name, reason: String(reflecting: error)))
                return nil
            }
        }
        func sum(_ first: Int?, _ second: Int?) -> Int? {
            guard let first, let second, first <= Int.max - second else { return nil }
            return first + second
        }
        let instructions = try await measure("nativeInstructionTokens") {
            try await model.tokenCount(for: Instructions { configuration.instructions })
        }
        let tools = try await measure("nativeToolRegistrationTokens") {
            if nativeTools.isEmpty { return 0 }
            return try await model.tokenCount(for: nativeTools)
        }
        let guidedSchema = try await measure("nativeGuidedSchemaTokens") {
            guard let decision else { return 0 }
            return try await (model as? any SBJLanguageModelMetrics)?.assistantTokenCount(for: decision.schema)
        }
        // Measure the actual combined instructions/tool definitions as one native
        // transcript when supported, rather than pretending independent counts add exactly.
        func registrationTranscriptTokens(for tools: [any Tool]) async throws -> Int? {
            guard let system = model as? SystemLanguageModel else { return nil }
            let definitions = tools.map { tool in
                Transcript.ToolDefinition(name: tool.name, description: tool.description, parameters: tool.parameters)
            }
            let initial = Transcript(entries: [.instructions(.init(segments: [.text(.init(content: configuration.instructions))], toolDefinitions: definitions))])
            let count: Int = try await system.tokenCount(for: initial)
            return count
        }
        let transcript = try await measure("nativeRegistrationTranscriptTokens") {
            try await registrationTranscriptTokens(for: nativeTools)
        }
        for (index, tool) in nativeTools.enumerated() {
            let prefix = "nativeTool.\(tool.name)"
            _ = try await measure(prefix + ".standaloneTokens") {
                try await model.tokenCount(for: [tool])
            }
            let remainingTools = nativeTools.enumerated().filter { $0.offset != index }.map { $0.element }
            let without = try await measure(prefix + ".registrationWithoutTokens") {
                try await registrationTranscriptTokens(for: remainingTools)
            }
            let marginal = transcript.flatMap { full in without.map { full - $0 } }
            observe(.resourceMeasurement(name: prefix + ".marginalRegistrationTokens", value: marginal.flatMap { $0 >= 0 ? $0 : nil }))
        }
        let registration = transcript ?? sum(instructions, tools)
        observe(.preparedPayload("Registration token budget source: \(transcript != nil ? "native instruction/tool transcript" : "sum of independently measured instructions and tools (estimate)")" +
            (guided ? "; guided generation schema measured separately and added (estimate)." : ".")))
        return sum(registration, guidedSchema)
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
        case .none: return nil
        }
    }
}
#endif
