#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

/// Application dispatch for one user turn, not a second inference engine.
/// The native session owns the lifetime and visibility of the session property;
/// this object only preserves the typed actor boundary and revokes access if
/// an outstanding callback survives the end of the turn. Main-actor isolation
/// protects the closures; SBJBridgeTurn separately serializes actor execution.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
final class SBJNativeTurnContext {
	private let handler: SBJAIExecuteTool
	private let observer: @MainActor (SBJAIProviderObservation) -> Void
	private var active = true

	init(execute: @escaping SBJAIExecuteTool, observe: @escaping @MainActor (SBJAIProviderObservation) -> Void) {
		handler = execute
		observer = observe
	}

	func finish() { active = false }

	func checkActive() throws {
		try Task.checkCancellation()
		guard active else { throw CancellationError() }
	}

	func execute(_ call: SBJAIToolCall) async throws -> SBJPathResponse {
		try checkActive()
		let result = try await handler(call)
		try checkActive()
		return result
	}

	func observe(_ observation: SBJAIProviderObservation) {
		guard active, !Task.isCancelled else { return }
		observer(observation)
	}
}

/// SDK 27 shares properties between profiles and tools. Set the turn context
/// on LanguageModelSession.properties before respond; clear it once the call
/// unwinds. No activation IDs, manual relay, or synthetic native lifecycle.
/// https://developer.apple.com/documentation/foundationmodels/languagemodelsession/properties
/// https://developer.apple.com/documentation/foundationmodels/composing-dynamic-sessions-with-instructions-and-profiles
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SessionPropertyValues {
	@SessionPropertyEntry var sbjActiveTurn: SBJNativeTurnContext? = nil
	@SessionPropertyEntry var sbjSynthesisOnly: Bool = false
}

/// Native dynamic instructions are evaluated by Apple. Keep the registration
/// stable for this profile; capability changes still require a compatible
/// session identity. Completion changes mode, not registration.
/// Changing the instruction/tool prefix can invalidate the native KV cache.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAppleSessionInstructions: DynamicInstructions {
	let instructions: String
	let tools: [any Tool]

	var body: some DynamicInstructions {
		Instructions { instructions }
		tools
	}
}

/// Foundation Models owns model configuration, tool calling and continuation.
/// A single native profile is sufficient for the current capability set.
/// A session property changes the native tool-calling mode for the remainder
/// of this turn, without replacing tools or starting another inference. Native callbacks
/// observe the real transcript lifecycle independent of actor dispatch audit.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAppleSessionProfile: LanguageModelSession.DynamicProfile {
	let model: any LanguageModel
	let instructions: SBJAppleSessionInstructions
	let maximumResponseTokens: Int

	@SessionProperty(\.sbjActiveTurn)
	private var turn
	@SessionProperty(\.sbjSynthesisOnly)
	private var synthesisOnly

	init(model: any LanguageModel, instructions: SBJAppleSessionInstructions, maximumResponseTokens: Int) {
		self.model = model
		self.instructions = instructions
		self.maximumResponseTokens = maximumResponseTokens
	}

	var body: some LanguageModelSession.DynamicProfile {
		Profile {
			instructions
		}
		.model(model)
		.maximumResponseTokens(maximumResponseTokens)
		// Apple reevaluates the profile between model continuations. Allowed
		// lets the model choose whether tools are needed; disallowed permits
		// synthesis from evidence already returned. Do not globally require tools.
		// https://developer.apple.com/videos/play/wwdc2026/242/
		.toolCallingMode(synthesisOnly ? .disallowed : .allowed)
		.transcriptErrorHandlingPolicy(.revertTranscript)
		.onToolCall { call in
			// Called by the framework before Tool.call. This is the native
			// call identity, not the actor's independent exchange identifier.
			guard let turn else { throw CancellationError() }
			try await turn.checkActive()
			await turn.observe(.lifecycle("Native tool call: \(call.toolName); native call ID: \(call.id)"))
		}
		.onToolOutput { call, _ in
			// Native receipt of output is different from a successful actor
			// operation; neither implies that inference has completed.
			await turn?.observe(.lifecycle("Native tool output: \(call.toolName); native call ID: \(call.id)"))
		}
		.onResponse {
			await turn?.observe(.lifecycle("Native profile produced a response."))
		}
	}
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
func SBJNativeTools(definitions: [SBJAIToolDefinition]) throws -> [any Tool] {
	try definitions.map { definition -> any Tool in
		guard let operation = SBJPathTool(rawValue: definition.name), definition == operation.definition else {
			throw SBJAIError.unsupportedModelInput
		}
		return try SBJNativePathTool(operation: operation)
	}
}
#endif
