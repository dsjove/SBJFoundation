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
	private let streamsResponses: Bool
    private let maximumResponseTokens: Int
    private let maximumGuidedCorrectionAttempts: Int

	init(
		native: LanguageModelSession,
		model: any LanguageModel,
		relay: SBJNativeToolRelay,
		decision: SBJNativeGuidedDecision?,
		streamsResponses: Bool,
		maximumResponseTokens: Int,
		maximumGuidedCorrectionAttempts: Int
	) {
        self.native = native; self.model = model; self.relay = relay; self.decision = decision
		self.streamsResponses = streamsResponses
        self.maximumResponseTokens = maximumResponseTokens
        self.maximumGuidedCorrectionAttempts = maximumGuidedCorrectionAttempts
    }

    func prewarm() async throws {
        try Task.checkCancellation()
        native.prewarm()
    }

    func contextTokens() async throws -> Int? {
        guard let system = model as? SystemLanguageModel else { return nil }
        return try await system.tokenCount(for: native.transcript)
    }

    func respond(to input: SBJAIModelInput, observe: @escaping @MainActor (SBJAIProviderObservation) -> Void,
                 executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput {
        guard !input.messages.isEmpty else { throw SBJAIError.unsupportedModelInput }
        let promptParts = try render(input.messages)
        let prompt = promptParts.joined()
        try Task.checkCancellation()
        let activation = relay.begin(executeTool, observe: observe)
        defer { relay.end(activation) }
		// Native autonomous generation uses Apple's default tool-calling mode.
		// GenerationOptions and dynamic profiles in SDK 27 also support
		// explicit tool modes; required mode needs an exit condition and is
		// inappropriate as a global conversational default. Evaluate any
		// orchestration change against actual tool trajectories. Our response
		// length option does not replace bridge callback and watchdog bounds.
		// https://developer.apple.com/videos/play/wwdc2026/242/
        var options = GenerationOptions()
        options.maximumResponseTokens = maximumResponseTokens
        do {
            if let decision {
                // Retry only malformed decisions, before any tool is dispatched.
                // Never replay a user turn or an already executed operation.
                var request = prompt
                var requestParts = promptParts
                for attempt in 0...maximumGuidedCorrectionAttempts {
                    let includeSchema = !hasSubmittedGuidedSchema
                    observe(.submittedPrompt(parts: requestParts, guidedSchemaIncluded: includeSchema))
                    try await recordInputResources(request, observe: observe)
                    observe(.progress(input.isToolContinuation ? .waitingForModel : .thinking))
					let response: LanguageModelSession.Response<GeneratedContent>
					if streamsResponses {
						observe(.lifecycle("Starting native guided streaming inference."))
						let stream = native.streamResponse(to: request, schema: decision.schema, options: options,
						                                   contextOptions: .init(includeSchemaInPrompt: includeSchema))
						var previous: String?
						var receivedSnapshot = false
						for try await snapshot in stream {
							if !receivedSnapshot { observe(.lifecycle("First native guided snapshot.")); receivedSnapshot = true }
							try Task.checkCancellation()
							let visible = try? snapshot.content.value(String.self, forProperty: "response")
							if visible != previous {
								observe(.provisionalText(visible ?? ""))
								previous = visible
							}
						}
						observe(.progress(.finishingResponse))
						observe(.lifecycle("Native guided stream ended; collecting response."))
						response = try await stream.collect()
					} else {
						observe(.lifecycle("Starting native guided non-streaming inference."))
						response = try await native.respond(to: request, schema: decision.schema, options: options,
						                                    contextOptions: .init(includeSchemaInPrompt: includeSchema))
						observe(.progress(.finishingResponse))
					}
                    observe(.lifecycle("Native guided response collected."))
                    hasSubmittedGuidedSchema = true
                    observe(.receivedPayload(response.content.jsonString))
                    observe(.resourceMeasurement(name: "nativeInputTokens", value: response.usage.input.totalTokenCount))
                    observe(.resourceMeasurement(name: "nativeOutputTokens", value: response.usage.output.totalTokenCount))
                    try Task.checkCancellation()
                    do { return try decision.output(response.content) }
                    catch {
                        observe(.provisionalText(""))
                        guard attempt < maximumGuidedCorrectionAttempts else { throw SBJAIError.unexpectedModelOutput }
                        request = "The previous decision was invalid. No operation was executed for that decision. Continue the current User request: choose exactly one response or one available operation with its required typed arguments."
                        requestParts = [request]
                    }
                }
                throw SBJAIError.unexpectedModelOutput
            }
            observe(.submittedPrompt(parts: promptParts, guidedSchemaIncluded: nil))
            try await recordInputResources(prompt, observe: observe)
            observe(.progress(.thinking))
			let response: LanguageModelSession.Response<String>
			if streamsResponses {
				observe(.lifecycle("Starting native autonomous streaming inference."))
				let stream = native.streamResponse(to: prompt, options: options)
				var receivedSnapshot = false
				for try await snapshot in stream {
					if !receivedSnapshot { observe(.lifecycle("First native autonomous snapshot.")); receivedSnapshot = true }
					try Task.checkCancellation()
					observe(.provisionalText(snapshot.content))
				}
				observe(.progress(.finishingResponse))
				observe(.lifecycle("Native autonomous stream ended; collecting response."))
				response = try await stream.collect()
			} else {
				observe(.lifecycle("Starting native autonomous non-streaming inference."))
				response = try await native.respond(to: prompt, options: options)
				observe(.progress(.finishingResponse))
			}
			// The callback-return audit and a collected model response are
			// different observations. For diagnosis compare Apple's transcript
			// call/output/response entries; errors may roll back their history.
			// https://developer.apple.com/documentation/foundationmodels/inspecting-session-transcripts-and-reporting-model-feedback
            observe(.lifecycle("Native autonomous response collected."))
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
        observe(.progress(.preparingContext))
        observe(.lifecycle("Measuring native rendered prompt."))
        let promptCount = try? await model.tokenCount(for: prompt)
        try Task.checkCancellation()
        observe(.resourceMeasurement(name: "nativeRenderedPromptTokens", value: promptCount))
        observe(.lifecycle("Measuring native transcript before inference."))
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
                    parts.append("Tool result for call \(id) (data):\n")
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
