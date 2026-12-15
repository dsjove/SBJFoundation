#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
final class SBJAppleAIProviderSession: SBJAIProviderSession {
    private let native: LanguageModelSession
    private let model: any LanguageModel
    private let relay: SBJNativeToolRelay
    private let decision: SBJNativeGuidedDecision?
    private var guided: Bool { decision != nil }
    // The decision schema is immutable for this native session. Keep constrained
    // decoding on every exchange without adding its prompt text repeatedly.
    private var hasSubmittedGuidedSchema = false
    private let registeredToolNames: [String]
    private var structural: Bool { guided || !registeredToolNames.isEmpty }

    init(native: LanguageModelSession, model: any LanguageModel, relay: SBJNativeToolRelay, decision: SBJNativeGuidedDecision?, registeredToolNames: [String]) {
        self.native = native; self.model = model; self.relay = relay; self.decision = decision
        self.registeredToolNames = registeredToolNames
    }

    func prewarm() async throws {
        try Task.checkCancellation()
        native.prewarm()
    }

    func contextTokens() async throws -> Int? {
        guard let system = model as? SystemLanguageModel else { return nil }
        return try await system.tokenCount(for: native.transcript)
    }

    func respond(to input: SBJAIModelInput) async throws -> SBJAIModelOutput {
        try await respond(to: input, observe: { _ in })
    }

    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void) async throws -> SBJAIModelOutput {
        try await respond(to: input, observe: observe, executeTool: { _ in throw SBJAIError.unsupportedModelInput })
    }

    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void,
                 executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput {
        guard input.tools.isEmpty, input.responseSchema == nil, !input.messages.isEmpty else { throw SBJAIError.unsupportedModelInput }
        let promptParts = try render(input.messages)
        let prompt = promptParts.joined()
        try Task.checkCancellation()
        let activation = relay.begin(executeTool)
        defer { relay.end(activation) }
        var options = GenerationOptions()
        if structural { options.maximumResponseTokens = 768 }
        do {
            if let decision {
                // Retry only malformed decisions, before any tool is dispatched.
                // Never replay a user turn or an already executed operation.
                var request = prompt
                var requestParts = promptParts
                for attempt in 0..<3 {
                    let includeSchema = !hasSubmittedGuidedSchema
                    observe(.submittedPrompt(parts: requestParts, guidedSchemaIncluded: includeSchema))
                    try await recordInputResources(request, observe: observe)
                    let stream = native.streamResponse(to: request, schema: decision.schema, options: options,
                                                       contextOptions: .init(includeSchemaInPrompt: includeSchema))
                    var previous: String?
                    for try await snapshot in stream {
                        try Task.checkCancellation()
                        let visible = try? snapshot.content.value(String.self, forProperty: "response")
                        if visible != previous {
                            observe(.provisionalText(visible ?? ""))
                            previous = visible
                        }
                    }
                    let response = try await stream.collect()
                    hasSubmittedGuidedSchema = true
                    observe(.receivedPayload(response.content.jsonString))
                    observe(.resourceMeasurement(name: "nativeInputTokens", value: response.usage.input.totalTokenCount))
                    observe(.resourceMeasurement(name: "nativeOutputTokens", value: response.usage.output.totalTokenCount))
                    try Task.checkCancellation()
                    do { return try decision.output(response.content) }
                    catch {
                        observe(.provisionalText(""))
                        guard attempt < 2 else { throw SBJAIError.unexpectedModelOutput }
                        request = "The previous decision was invalid. No operation was executed for that decision. Continue the current User request: choose exactly one response or one available operation with its required typed arguments."
                        requestParts = [request]
                    }
                }
                throw SBJAIError.unexpectedModelOutput
            }
            observe(.submittedPrompt(parts: promptParts, guidedSchemaIncluded: nil))
            try await recordInputResources(prompt, observe: observe)
            let stream = native.streamResponse(to: prompt, options: options)
            for try await snapshot in stream {
                try Task.checkCancellation()
                observe(.provisionalText(snapshot.content))
            }
            let response = try await stream.collect()
            observe(.receivedPayload(response.content))
            observe(.resourceMeasurement(name: "nativeInputTokens", value: response.usage.input.totalTokenCount))
            observe(.resourceMeasurement(name: "nativeOutputTokens", value: response.usage.output.totalTokenCount))
            try Task.checkCancellation()
            return .text(response.content)
        } catch let error as LanguageModelError {
            if case .contextSizeExceeded = error {
                // The native error does not distinguish prompt, tool result, or
                // output exhaustion. Preserve actual known transcript occupancy.
                let count = try? await contextTokens()
                try Task.checkCancellation()
                observe(.resourceMeasurement(name: "nativeTranscriptTokensAtContextLimit", value: count))
                throw SBJAIError.contextLimit
            }
            throw error
        }
    }

    private func recordInputResources(_ prompt: String, observe: @MainActor (SBJAIProviderObservation) -> Void) async throws {
        let promptCount = try? await model.tokenCount(for: prompt)
        try Task.checkCancellation()
        observe(.resourceMeasurement(name: "nativeRenderedPromptTokens", value: promptCount))
        let occupancy = try? await contextTokens()
        try Task.checkCancellation()
        observe(.resourceMeasurement(name: "nativeTranscriptTokensBeforeInference", value: occupancy))
    }

    private func render(_ messages: [SBJAIModelInput.Message]) throws -> [String] {
        if messages.allSatisfy({ if case .toolResult = $0 { true } else { false } }) {
            guard guided else { throw SBJAIError.unsupportedModelInput }
            var parts: [String] = []
            for message in messages {
                if case .toolResult(let id, let content) = message {
                    parts.append("Information Source result for call \(id) (data):\n")
                    parts.append(content)
                    parts.append("\n\n")
                }
            }
            parts.append("Continue the current User request using this evidence.")
            return parts
        }
        guard let last = messages.last, case .user(let userPrompt) = last else { throw SBJAIError.unsupportedModelInput }
        var parts: [String] = []
        for message in messages.dropLast() {
            switch message {
            case .historicalTurn(let user, let assistant):
                parts += ["Prior user: ", user.debugDescription, "\nPrior assistant: ", assistant.debugDescription, "\n\n"]
            case .context(let context):
                if !context.isEmpty { parts += ["Context (data):\n", context, "\n\n"] }
            default: throw SBJAIError.unsupportedModelInput
            }
        }
        // Do not annotate ordinary user prompts, including the initial prompt
        // of a discovery/DataDefinition session. Restore real context only.
        if !parts.isEmpty { parts.append("Current user:\n") }
        parts.append(userPrompt)
        return parts
    }
}
#endif
