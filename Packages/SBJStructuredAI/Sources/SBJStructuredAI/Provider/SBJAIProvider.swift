import Foundation

/// Provider-neutral inference boundary. Native adapters translate the wire contract;
/// they do not resolve structural addresses or execute domain operations.
@MainActor
public protocol SBJAIProvider {
    var availability: SBJAIAvailability { get }
    /// Explicit opt-in: providers must support session registration and either
    /// native callbacks or correlated tool-call/result continuation.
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
    public let communication: SBJAICommunication
	public let streamsResponses: Bool
    public let maximumResponseTokens: Int
    public let maximumGuidedCorrectionAttempts: Int

    public init(
        instructions: String,
        tools: [SBJAIToolDefinition],
        communication: SBJAICommunication,
		streamsResponses: Bool,
        maximumResponseTokens: Int,
        maximumGuidedCorrectionAttempts: Int
    ) {
        self.instructions = instructions
        self.tools = tools
        self.communication = communication
		self.streamsResponses = streamsResponses
        self.maximumResponseTokens = max(1, maximumResponseTokens)
        self.maximumGuidedCorrectionAttempts = max(0, maximumGuidedCorrectionAttempts)
    }
}

/// A session-owned callback is activated only for the current inference.
public typealias SBJAIExecuteTool = @MainActor @Sendable (SBJAIToolCall) async throws -> String

@MainActor
public protocol SBJAIProviderSession {
    func prewarm() async throws
    /// Provider-measured current transcript occupancy, if available.
    func contextTokens() async throws -> Int?
    func respond(to input: SBJAIModelInput, observe: @escaping @MainActor (SBJAIProviderObservation) -> Void, executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput
}

public enum SBJAIProviderObservation: Sendable {
    case lifecycle(String)
    case submittedPayload(String)
    /// Native prompt fragments, concatenated verbatim in order. The optional
    /// schema flag describes native generation configuration, not prompt text.
    case submittedPrompt(parts: [String], guidedSchemaIncluded: Bool?)
    case receivedPayload(String)
    /// Complete provisional text snapshot, not a delta or completed response.
    case provisionalText(String)
    case resourceMeasurement(name: String, value: Int?)
	case progress(SBJAssistantProgress)
}

public extension SBJAIProviderSession {
    func contextTokens() async throws -> Int? { nil }
    func prewarm() async throws {}
}

/// Tool schema is serialized JSON Schema, independent of the structural evidence encoding.
public struct SBJAIToolDefinition: Sendable, Equatable {
    public let name: String
    public let description: String
    public let schema: Data

    public init(name: String, description: String, schema: Data) {
        self.name = name
        self.description = description
        self.schema = schema
    }
}

public struct SBJAIModelInput: Sendable {
    public enum Message: Sendable {
        case user(String)
        case context(String)
        /// A completed prior turn, explicitly restored into a replacement session.
        case historicalTurn(user: String, assistant: String)
        case toolResult(id: String, content: String)
    }
    public let messages: [Message]
    var isToolContinuation: Bool {
        !messages.isEmpty && messages.allSatisfy {
            if case .toolResult = $0 { return true }
            return false
        }
    }
    public init(messages: [Message]) {
        self.messages = messages
    }
}

public enum SBJAIModelOutput: Sendable {
    case text(String)
    case toolCalls([SBJAIToolCall])
}

public struct SBJAIToolCall: Sendable {
    public let id: String
    public let name: String
    public let arguments: Data

    public init(id: String, name: String, arguments: Data) {
        self.id = id
        self.name = name
        self.arguments = arguments
    }
}
