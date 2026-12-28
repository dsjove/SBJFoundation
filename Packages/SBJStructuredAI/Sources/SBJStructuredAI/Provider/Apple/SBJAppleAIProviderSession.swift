#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
final class SBJAppleAIProviderSession: SBJAIProviderSession {
	private let native: LanguageModelSession
	private let model: any LanguageModel
	private let streamsResponses: Bool

	init(
		native: LanguageModelSession,
		model: any LanguageModel,
		streamsResponses: Bool
	) {
		self.native = native; self.model = model
		self.streamsResponses = streamsResponses
	}

	func prewarm() async throws {
		try Task.checkCancellation()
		native.prewarm()
	}

	func contextTokens() async throws -> Int? {
		guard let system = model as? SystemLanguageModel else { return nil }
		return try await system.tokenCount(for: native.transcript)
	}

	func restrictToolsToSynthesis() {
		guard native.properties.sbjActiveTurn != nil else { return }
		native.properties.sbjSynthesisOnly = true
	}

	func resetHistoryAfterContextLimit() -> Bool {
		// Native revert policy has already discarded the failed request. Only
		// edit completed retained history while idle, never during generation.
		guard !native.isResponding, native.properties.sbjActiveTurn == nil,
			  !native.properties.history.isEmpty else { return false }
		native.properties.history = []
		return true
	}

	func respond(
		to input: SBJAIModelInput,
		observe: @escaping @MainActor (SBJAIProviderObservation) -> Void,
		executeTool: @escaping SBJAIExecuteTool
	) async throws -> SBJAIModelOutput {
		guard !input.messages.isEmpty else {
			observe(.diagnostic(kind: .failure, message: "Native input rejected: no messages."))
			throw SBJAIError.unsupportedModelInput
		}
		try Task.checkCancellation()
		// Session properties replace the custom activation-ID relay. The
		// provider session is never reused while responding;
		// retain application cancellation checks for late, noncooperative work.
		// Protect the host dispatch context from accidental overwrite before
		// the native session itself can reject a concurrent respond request.
		guard native.properties.sbjActiveTurn == nil, !native.isResponding else {
			observe(.diagnostic(kind: .failure, message: "Native input rejected: session already responding."))
			throw SBJAIError.operationInProgress
		}
		let rendered: ([String], [Transcript.Entry])
		do { rendered = try Self.render(input.messages) }
		catch {
			observe(.diagnostic(kind: .failure, message: "Native input rendering failed: \(String(describing: error))"))
			throw error
		}
		let (promptParts, history) = rendered
		let prompt = promptParts.joined()
		// The native history view excludes the instructions entry and preserves
		// the registered tools. Appending completed turns preserves their roles.
		// https://developer.apple.com/documentation/foundationmodels/transcript/history
		if !history.isEmpty {
			guard native.properties.history.isEmpty else {
				observe(.diagnostic(kind: .failure, message: "Native history restoration rejected: existing history is not empty."))
				throw SBJAIError.unsupportedModelInput
			}
			native.properties.history.append(contentsOf: history)
		}
		native.properties.sbjSynthesisOnly = false
		let turn = SBJNativeTurnContext(execute: executeTool, observe: observe)
		native.properties.sbjActiveTurn = turn
		defer {
			turn.finish()
			native.properties.sbjActiveTurn = nil
			native.properties.sbjSynthesisOnly = false
		}
		// Generation and continuation settings live on the native profile.
		do {
			observe(.submittedPrompt(parts: promptParts))
			try await recordInputResources(prompt, observe: observe)
			observe(.progress(.thinking))
			let response: LanguageModelSession.Response<String>
			if streamsResponses {
				observe(.diagnostic(kind: .inference, message: "Starting native autonomous streaming inference."))
				let stream = native.streamResponse(to: prompt)
				var receivedSnapshot = false
				for try await snapshot in stream {
					if !receivedSnapshot { observe(.diagnostic(kind: .inference, message: "First native autonomous snapshot.")); receivedSnapshot = true }
					try Task.checkCancellation()
					observe(.provisionalText(snapshot.content))
				}
				observe(.progress(.finishingResponse))
				observe(.diagnostic(kind: .inference, message: "Native autonomous stream ended; collecting response."))
				response = try await stream.collect()
			} else {
				observe(.diagnostic(kind: .inference, message: "Starting native autonomous non-streaming inference."))
				response = try await native.respond(to: prompt)
				observe(.progress(.finishingResponse))
			}
			// The profile tool-output observation and a collected model response are
			// different observations. For diagnosis compare Apple's transcript
			// call/output/response entries; errors may roll back their history.
			// https://developer.apple.com/documentation/foundationmodels/inspecting-session-transcripts-and-reporting-model-feedback
			observe(.diagnostic(kind: .inference, message: "Native response collected."))
			observe(.receivedPayload(response.content))
			observe(.resourceMeasurement(name: "nativeInputTokens", value: response.usage.input.totalTokenCount))
			observe(.resourceMeasurement(name: "nativeOutputTokens", value: response.usage.output.totalTokenCount))
			try Task.checkCancellation()
			return .text(response.content)
		// Unwrap the framework's typed tool error rather than parsing a
		// diagnostic string. Transcript rollback does not undo host effects.
		// https://developer.apple.com/documentation/foundationmodels/languagemodelsession/toolcallerror
		} catch let error as LanguageModelSession.ToolCallError {
			observe(.diagnostic(kind: .failure, message: "Native tool callback failed: \(String(describing: error))"))
			throw error.underlyingError
		} catch let error as LanguageModelError {
			observe(.diagnostic(kind: .failure, message: "Native language model error: \(String(describing: error))"))
			if case .contextSizeExceeded = error {
				// The native error does not distinguish prompt, tool result, or
				// output exhaustion. Preserve actual known transcript occupancy.
				try await measure("nativeTranscriptTokensAtContextLimit", observe: observe) {
					try await contextTokens()
				}
				throw SBJAIError.contextLimit
			}
			throw error
		}
	}

	private func recordInputResources(_ prompt: String, observe: @MainActor (SBJAIProviderObservation) -> Void) async throws {
		observe(.progress(.preparingContext))
		observe(.diagnostic(kind: .measurement, message: "Measuring native rendered prompt."))
		try await measure("nativeRenderedPromptTokens", observe: observe) {
			try await model.measuredTokens(for: prompt)
		}
		observe(.diagnostic(kind: .measurement, message: "Measuring native transcript before inference."))
		try await measure("nativeTranscriptTokensBeforeInference", observe: observe) {
			try await contextTokens()
		}
	}

	/// Measurement failures remain diagnostic; unknown measurements do not
	/// become zero or alter admission. Preserve the existing cancellation check.
	private func measure(_ name: String, observe: @MainActor (SBJAIProviderObservation) -> Void,
						 operation: @MainActor () async throws -> Int?) async throws {
		let count: Int?
		do { count = try await operation() }
		catch {
			count = nil
			observe(.diagnostic(kind: .failure, message: "Native measurement \(name) failed: \(String(describing: error))"))
		}
		try Task.checkCancellation()
		observe(.resourceMeasurement(name: name, value: count))
	}

	static func render(_ messages: [SBJAIModelInput.Message]) throws -> ([String], [Transcript.Entry]) {
		guard let last = messages.last, case .user(let userPrompt) = last else { throw SBJAIError.unsupportedModelInput }
		var parts: [String] = []
		var history: [Transcript.Entry] = []
		for message in messages.dropLast() {
			switch message {
			case .historicalTurn(let user, let assistant):
				// Restore native roles, not text pretending to be a conversation.
				// Only completed application turns are supplied; never invent tool
				// calls/output entries from an audit or replay an uncertain effect.
				history.append(.prompt(.init(id: UUID().uuidString, metadata: [:], segments: [.text(.init(content: user))], options: GenerationOptions(), responseFormat: nil, contextOptions: ContextOptions(includeSchemaInPrompt: nil, reasoningLevel: nil))))
				history.append(.response(.init(id: UUID().uuidString, metadata: [:], segments: [.text(.init(content: assistant))])))
			case .context(let context):
				if !context.isEmpty { parts += ["Context (data):\n", context, "\n\n"] }
			default: throw SBJAIError.unsupportedModelInput
			}
		}
		// Do not annotate ordinary user prompts, including the initial prompt
		// of a discovery/DataDefinition session. Restore real context only.
		if !parts.isEmpty { parts.append("Current user:\n") }
		parts.append(userPrompt)
		return (parts, history)
	}
}
#endif
