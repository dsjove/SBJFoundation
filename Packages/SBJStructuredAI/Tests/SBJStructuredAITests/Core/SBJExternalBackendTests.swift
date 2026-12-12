import Foundation
import SBJStructure
import Testing
import SBJStructuredAI

// Deliberately not @testable: this provider is a genuine package client.
@MainActor
private final class ExternalBackend: SBJAIBackend {
    var availabilityState: SBJAssistantState { .ready }
    var providerName: String { "External test" }
    var capabilityDiagnostics: [String] { [] }
    func availabilityMessage(for state: SBJAssistantState) -> String? { nil }
    func prepare() async throws {}
    func tokenCount(for text: String) async throws -> Int? { nil }
    func instructionTokenCount(for text: String) async throws -> Int? { nil }
    func contextCapacity() async throws -> Int? { nil }
    func contextLimit(for error: any Error) -> SBJAIContextLimit? { nil }
    func makeTools(_ request: SBJAISessionToolsRequest) -> any SBJAISessionTools {
        ExternalTools(tools: Result { try request.portableTools(tokenCount: { _ in nil }, contextCapacity: { nil }) })
    }
}

@MainActor
private struct ExternalTools: SBJAISessionTools {
    let tools: Result<[SBJAIProviderTool], any Error>
    var descriptors: [SBJAIToolDescriptor] { (try? tools.get().map(\.descriptor)) ?? [] }
    func tokenCount() async throws -> Int? { nil }
    func tokenCount(at index: Int) async throws -> Int? { nil }
    func makeSession(instructions: String, history: (any SBJAIHistory)?) -> any SBJAISession {
        ExternalSession(tools: tools, instructions: instructions)
    }
}

@MainActor
private struct ExternalHistory: SBJAIHistory {
    let entries: [String]
    let toolNames: [String]
    var diagnosticText: String { entries.joined(separator: "\n") }
    var entryCount: Int { entries.count }
    var toolDefinitionDiagnostics: [String] { [] }
    func recoveryHistory() -> (any SBJAIHistory)? { nil }
    func turnDiagnostics(response: String) -> [String] { [] }
}

@MainActor
private final class ExternalSession: SBJAISession {
    let tools: Result<[SBJAIProviderTool], any Error>
    let instructions: String
    var entries: [String]
    init(tools: Result<[SBJAIProviderTool], any Error>, instructions: String) {
        self.tools = tools
        self.instructions = instructions
        entries = [instructions]
    }
    var history: any SBJAIHistory { ExternalHistory(entries: entries, toolNames: (try? tools.get().map { $0.descriptor.name }) ?? []) }
    var initialHistory: any SBJAIHistory { ExternalHistory(entries: [instructions], toolNames: (try? tools.get().map { $0.descriptor.name }) ?? []) }
    func prewarm() {}
    func respond(to prompt: String) async throws -> String {
        let read = try #require(tools.get().first { $0.descriptor.name == "readValue" })
        let response = try await read.call(arguments: Data(#"{"keyPath":["Servings"]}"#.utf8))
        entries += [prompt, response]
        return response
    }
}

@Suite("Public external backend")
@MainActor
struct SBJExternalBackendTests {
    @Test func hostPolicyIsIndependentOfProviderReadiness() async throws {
        let backend = ExternalBackend()
        let enabled = SBJAIConfiguration(languageModel: .backend(backend), domainInstructions: "Recipe")
        let disabled = SBJAIConfiguration(languageModel: .backend(backend), isEnabled: false, domainInstructions: "Recipe")
        #expect(SBJAIAvailability.state(for: enabled) == .ready)
        #expect(SBJAIAvailability.isVisible(for: enabled))
        #expect(SBJAIAvailability.state(for: disabled) == .unsupported)
        #expect(!SBJAIAvailability.isVisible(for: disabled))
        var reads = 0
        let assistant = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: {
            reads += 1
            return nil as SBJAssistantDocument<SBJStructureSampleModel>?
        }), configuration: disabled)
        #expect(assistant == nil)
        #expect(reads == 0)
    }

    @Test func externalProviderUsesSharedToolsAndPublicFactory() async throws {
        let document = SBJAssistantDocument(id: "external", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let result = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { document }), configuration: .init(languageModel: .backend(ExternalBackend()), domainInstructions: "External test domain.",
            reasoning: .init(semanticMatching: SBJAILexicalSemanticMatching())))
        let assistant = try #require(result)
        assistant.activate()
        defer { assistant.deactivate() }
        try #require(assistant.canSubmit)
        assistant.submit("Read the servings")
        #expect(assistant.messages.contains { $0.speaker == .user && $0.text == "Read the servings" })
        let deadline = ContinuousClock.now.advanced(by: .seconds(30))
        while assistant.isResponding && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(!assistant.isResponding, "External provider did not finish within 30 seconds. \(assistant.frameworkDiagnostics.joined(separator: "\n"))")
        let answer = try #require(assistant.messages.last)
        #expect(answer.speaker == .assistant)
        #expect(answer.text == "value: \(document.content.servings)")
    }
}
