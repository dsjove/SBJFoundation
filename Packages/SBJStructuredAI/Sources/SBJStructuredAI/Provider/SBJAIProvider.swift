import Foundation

/// Provider-neutral inference boundary. Native adapters translate the wire contract;
/// they do not resolve structural addresses or execute domain operations.
@MainActor
public protocol SBJAIProvider {
    var availability: SBJAIAvailability { get }
    /// Explicit opt-in: providers must support session registration and either
    /// native callbacks or correlated tool-call/result continuation.
    var supportsStructuralTools: Bool { get }
    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration) async throws -> Int?
    /// Observe actual preparation payloads and component counts before a session is created.
    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
                           observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int?
    func contextCapacity() async throws -> Int?
    func tokenCount(for content: String) async throws -> Int?
    func prepare() async throws
    func makeSession(instructions: String) async throws -> any SBJAIProviderSession
    func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession
}

public extension SBJAIProvider {
    var supportsStructuralTools: Bool { false }
    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration) async throws -> Int? {
        // A text count cannot establish tool registration overhead.
        guard configuration.tools.isEmpty else { return nil }
        return try await tokenCount(for: configuration.instructions)
    }

    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
                           observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int? {
        try await sessionTokenCount(for: configuration)
    }

    func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
        guard configuration.tools.isEmpty else { throw SBJAIError.unsupportedModelInput }
        return try await makeSession(instructions: configuration.instructions)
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

/// Session-scoped registration; per-exchange tools remain a separate wire option.
public struct SBJAIProviderSessionConfiguration: Sendable, Equatable {
    public let instructions: String
    public let tools: [SBJAIToolDefinition]
    public let communication: SBJAICommunication

    public init(instructions: String, tools: [SBJAIToolDefinition], communication: SBJAICommunication = .autonomous) {
        self.instructions = instructions
        self.tools = tools
        self.communication = communication
    }
}

/// A session-owned callback is activated only for the current inference.
public typealias SBJAIExecuteTool = @MainActor @Sendable (SBJAIToolCall) async throws -> String

@MainActor
public protocol SBJAIProviderSession {
    func prewarm() async throws
    /// Provider-measured current transcript occupancy, if available.
    func contextTokens() async throws -> Int?
    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void, executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput
    func respond(to input: SBJAIModelInput) async throws -> SBJAIModelOutput
    /// Observe actual adapter-visible payloads when supported. Older providers
    /// keep the neutral input/output journal without claiming native visibility.
    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void) async throws -> SBJAIModelOutput
}

public enum SBJAIProviderObservation: Sendable {
    case submittedPayload(String)
    /// Native prompt fragments, concatenated verbatim in order. The optional
    /// schema flag describes native generation configuration, not prompt text.
    case submittedPrompt(parts: [String], guidedSchemaIncluded: Bool?)
    case receivedPayload(String)
    /// Complete provisional text snapshot, not a delta or completed response.
    case provisionalText(String)
    case resourceMeasurement(name: String, value: Int?)
}

public extension SBJAIProviderSession {
    func contextTokens() async throws -> Int? { nil }
    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void, executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput {
        try await respond(to: input, observe: observe)
    }

    func prewarm() async throws {}
    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void) async throws -> SBJAIModelOutput {
        try await respond(to: input)
    }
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
    public let tools: [SBJAIToolDefinition]
    public let responseSchema: Data?

    public init(messages: [Message], tools: [SBJAIToolDefinition], responseSchema: Data?) {
        self.messages = messages
        self.tools = tools
        self.responseSchema = responseSchema
    }
}

public enum SBJAIModelOutput: Sendable {
    case text(String)
    case structured(Data)
    case toolCalls([SBJAIToolCall], accompanyingText: String?)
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
