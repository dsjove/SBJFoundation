import Foundation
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
        let response = try await read.call(arguments: Data(#"{"keyPath":[]}"#.utf8))
        entries += [prompt, response]
        return response
    }
}

@Suite("Public external backend")
@MainActor
struct SBJExternalBackendTests {
    @Test func externalProviderUsesSharedToolsAndPublicFactory() async throws {
        let document = SBJAssistantDocument(id: "external", revision: 1, content: 42, allowsEditing: false)
        let result = try await SBJAIAvailability.makeAssistant(snapshot: { document }, configuration: .init(languageModel: .backend(ExternalBackend()), domainInstructions: "External test domain."))
        #if arch(x86_64)
        #expect(result == nil)
        #else
        let assistant = try #require(result)
        assistant.activate()
        defer { assistant.deactivate() }
        assistant.submit("Read the value")
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while assistant.isResponding && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(!assistant.isResponding)
        #expect(assistant.messages.last?.text.contains("42") == true)
        #endif
    }
}
