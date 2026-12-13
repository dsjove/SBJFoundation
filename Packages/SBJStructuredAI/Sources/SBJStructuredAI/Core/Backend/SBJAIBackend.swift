import Foundation

/// Provider-neutral session configuration. Shared tool contracts live in Core/Tools;
/// native argument generation and session registration remain provider-owned.
/// Architecture: Provider boundary: adapt model capabilities, wire schemas,
/// sessions and resource measurements. Human expressions are opaque; do not infer
/// meaning, subjects, intent or relevance with handcrafted linguistic rules.
/// Provider-specific requirements remain here, never in deterministic execution.
@MainActor
public protocol SBJAIBackend {
    var availabilityState: SBJAssistantState { get }
    var providerName: String { get }
    func availabilityMessage(for state: SBJAssistantState) -> String?
    var capabilityDiagnostics: [String] { get }
    func prepare() async throws
    func tokenCount(for text: String) async throws -> Int?
    func instructionTokenCount(for text: String) async throws -> Int?
    func contextCapacity() async throws -> Int?
    func makeTools(_ request: SBJAISessionToolsRequest) -> any SBJAISessionTools
    func contextLimit(for error: any Error) -> SBJAIContextLimit?
}

public struct SBJAIContextLimit: Sendable {
    public let tokenCount: Int
    public let contextSize: Int
    public init(tokenCount: Int, contextSize: Int) {
        self.tokenCount = tokenCount
        self.contextSize = contextSize
    }
}

public struct SBJAIToolDescriptor: Sendable {
    public let name: String
    public let description: String
    public let includesSchemaInInstructions: Bool
    public init(name: String, description: String, includesSchemaInInstructions: Bool) {
        self.name = name
        self.description = description
        self.includesSchemaInInstructions = includesSchemaInInstructions
    }
}

public struct SBJAISessionToolsRequest {
    let snapshot: SBJSemanticReadSnapshot
    let semanticMatching: any SBJAISemanticMatchingStrategy
    let isCurrent: @MainActor @Sendable () -> Bool
    let structuralEncoding: any SBJStructuralEncoding
    let trace: SBJAIToolTrace
    let leafMutation: @MainActor @Sendable ([String], String) async throws -> String
    let collectionMutation: @MainActor @Sendable (SBJCollectionMutationRequest) async throws -> String
}

@MainActor
public protocol SBJAISessionTools {
    var descriptors: [SBJAIToolDescriptor] { get }
    func tokenCount() async throws -> Int?
    func tokenCount(at index: Int) async throws -> Int?
    func makeSession(instructions: String, history: (any SBJAIHistory)?) -> any SBJAISession
}

/// Immutable, provider-owned checkpoint. Never serialize or reinterpret native
/// transcript entries when restoring a conversation.
@MainActor
public protocol SBJAIHistory {
    var diagnosticText: String { get }
    var entryCount: Int { get }
    var toolNames: [String] { get }
    var toolDefinitionDiagnostics: [String] { get }
    func recoveryHistory() -> (any SBJAIHistory)?
    func turnDiagnostics(response: String) -> [String]
}

@MainActor
public protocol SBJAISession: AnyObject {
    var history: any SBJAIHistory { get }
    var initialHistory: any SBJAIHistory { get }
    func prewarm()
    func respond(to prompt: String) async throws -> String
}
