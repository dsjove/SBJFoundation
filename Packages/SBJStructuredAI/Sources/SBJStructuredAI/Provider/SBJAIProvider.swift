import Foundation

/// Provider-neutral inference boundary. Native adapters convert typed arguments and evidence;
/// they do not resolve structural addresses or execute domain operations.
@MainActor
public protocol SBJAIProvider {
	var availability: SBJAIAvailability { get }
	/// Explicit opt-in: providers must support session registration and typed tool callbacks.
	var supportsStructuralTools: Bool { get }
	/// Observe actual preparation payloads and component counts before a session is created.
	func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
						   observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int?
	func contextCapacity() async throws -> Int?
	func tokenCount(for content: String) async throws -> Int?
	func prepare() async throws
	func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession
}

public extension SBJAIProvider {
	var supportsStructuralTools: Bool { false }
	func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
						   observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int? {
		// A text count cannot establish tool registration overhead.
		guard configuration.tools.isEmpty else { return nil }
		return try await tokenCount(for: configuration.instructions)
	}
}

/// Preflight observations. A prepared payload is not an actual inference submission.
public enum SBJAIRegistrationObservation: Sendable {
	case preparedPayload(String)
	/// A separately identifiable native registration contribution.
	case preparedContent(name: String, text: String)
	case resourceMeasurement(name: String, value: Int?)
	case measurementFailure(name: String, reason: String)
}

/// Effective session registration, supplied by the configuration owner.
/// This transport does not choose communication or generation policy defaults.
public struct SBJAIProviderSessionConfiguration: Sendable, Equatable {
	public let instructions: String
	public let tools: [SBJAIToolDefinition]
	public let streamsResponses: Bool
	public let maximumResponseTokens: Int

	public init(
		instructions: String,
		tools: [SBJAIToolDefinition],
		streamsResponses: Bool,
		maximumResponseTokens: Int
	) {
		self.instructions = instructions
		self.tools = tools
		self.streamsResponses = streamsResponses
		self.maximumResponseTokens = max(1, maximumResponseTokens)
	}
}

/// A session-owned callback is activated only for the current inference.
public typealias SBJAIExecuteTool = @MainActor @Sendable (SBJAIToolCall) async throws -> SBJPathResponse

@MainActor
public protocol SBJAIProviderSession {
	func prewarm() async throws
	/// Request text synthesis from the current evidence, without another model request.
	func restrictToolsToSynthesis()
	/// Reset idle, rolled-back native history for a bounded read-only retry.
	/// False means a fresh session is required.
	func resetHistoryAfterContextLimit() -> Bool
	/// Provider-measured current transcript occupancy, if available.
	func contextTokens() async throws -> Int?
	func respond(
		to input: SBJAIModelInput,
		observe: @escaping @MainActor (SBJAIProviderObservation) -> Void,
		executeTool: @escaping SBJAIExecuteTool
	) async throws -> SBJAIModelOutput
}

public enum SBJAIProviderObservation: Sendable {
	/// Classify observed events at their source, without parsing diagnostic prose.
	public enum DiagnosticKind: Sendable, Equatable {
		case measurement, inference, toolCall, toolMetadata, toolOutput, reasoning, failure
	}

	case lifecycle(String)
	case diagnostic(kind: DiagnosticKind, message: String, toolName: String? = nil)
	case submittedPayload(String)
	/// Native prompt fragments, concatenated verbatim in order. These are prompt text, not registration schema.
	case submittedPrompt(parts: [String])
	case receivedPayload(String)
	/// Complete provisional text snapshot, not a delta or completed response.
	case provisionalText(String)
	/// Provider-side argument rejection before the typed bridge is entered.
	/// The callback ID is adapter-local, not a native transcript invocation ID.
	case rejectedToolCall(id: UUID, name: String, argumentBytes: Int, reason: String, evidence: String)
	case resourceMeasurement(name: String, value: Int?)
	case progress(SBJAssistantProgress)
}

public extension SBJAIProviderSession {
	func restrictToolsToSynthesis() {}
	func resetHistoryAfterContextLimit() -> Bool { false }
	func contextTokens() async throws -> Int? { nil }
	func prewarm() async throws {}
}

/// Connected tool identity and purpose. The native adapter owns its GenerationSchema.
public struct SBJAIToolDefinition: Sendable, Equatable {
 public let name: String
 public let description: String
 public init(name: String, description: String) {
  self.name = name
  self.description = description
 }
}

public struct SBJAIModelInput: Sendable {
	public enum Message: Sendable {
		case user(String)
		case context(String)
		/// A completed prior turn, explicitly restored into a replacement session.
		case historicalTurn(user: String, assistant: String)
	}
	public let messages: [Message]
	public init(messages: [Message]) {
		self.messages = messages
	}
}

public enum SBJAIModelOutput: Sendable {
	case text(String)
}

/// Native arguments have already been decoded. The diagnostic payload is not an
/// executable protocol; it is used only for reporting and resource bounds.
public struct SBJAIToolCall: Sendable {
 public let id: String
 public let name: String
 public let request: SBJPathRequest
 public let argumentDescription: String
 // Preserve the original admission metric; the display fallback is separate.
 private let hasSuppliedArgumentDescription: Bool
 var auditArgumentDescription: String { hasSuppliedArgumentDescription ? argumentDescription : request.auditDescription }
 public init(id: String, name: String, request: SBJPathRequest, argumentDescription: String? = nil) {
  self.id = id
  self.name = name
  self.request = request
  self.argumentDescription = argumentDescription ?? String(reflecting: request)
  self.hasSuppliedArgumentDescription = argumentDescription != nil
 }
}
