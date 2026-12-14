import Foundation
import Testing
import SBJStructuredAI

@Suite @MainActor
struct SBJAssistantViewModelTests {
    private func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        throw SBJAIError.operationInProgress
    }

    @Test func sharedPresentationSubmitsOnceAndResets() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant)
        await manager.prepare()
        manager.draft = "  \n"
        manager.send()
        #expect(assistant.messages.isEmpty)
        manager.draft = "Hello"
        manager.send()
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(assistant.messages.map(\.text) == ["Hello", "Response 1"])
        #expect(manager.messages.map(\.id) == assistant.messages.map(\.id))
        #expect(manager.exportTranscript().contains("Response 1"))
        manager.reset()
        #expect(assistant.messages.isEmpty)
        #expect(manager.exportTranscript().isEmpty)
        #expect(provider.preparations == 1)
    }

    @Test func stopAndResetRejectLateResponse() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant)
        manager.draft = "First"
        manager.send()
        try await waitUntil { !manager.isResponding }
        let old = try #require(provider.sessions.first)
        old.suspendResponse = true
        manager.draft = "Old"
        manager.send()
        defer { old.resumeResponse() }
        try await waitUntil { old.isResponding }
        manager.reset()
        manager.draft = "New"
        manager.send()
        old.resumeResponse()
        try await waitUntil { !manager.isResponding }
        #expect(assistant.messages.map(\.text) == ["New", "Response 1"])
        #expect(manager.error == nil)
    }
    @Test func provisionalTextIsNotACompletedMessageAndSynchronizeRejectsLateResponse() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant)
        try await assistant.send("First")
        let original = try #require(provider.sessions.first)
        original.provisionalSnapshot = "Incomplete"
        original.suspendResponse = true
        manager.draft = "Second"
        manager.send()
        defer { original.resumeResponse() }
        try await waitUntil { original.isResponding }
        #expect(manager.provisionalText == "Incomplete")
        #expect(!manager.exportTranscript().contains("Incomplete"))
        manager.synchronize()
        #expect(manager.provisionalText == nil)
        original.resumeResponse()
        manager.draft = "Third"
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(assistant.messages.last?.text == "Response 1")
        #expect(!assistant.messages.contains { $0.text == "Incomplete" })
        let replacement = try #require(provider.sessions.last)
        #expect(replacement.inputs.first?.messages.contains { if case .historicalTurn(let user, _) = $0 { user == "First" } else { false } } == true)
    }

    @Test func dictationRequiresExplicitSubmissionAndFeedbackOmitsContent() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant,
            options: .init(hasFeedbackDialog: true), speechInput: TestSpeechInput())
        manager.startDictation()
        try await waitUntil { !manager.isListening }
        #expect(manager.draft == "Dictated question")
        #expect(assistant.messages.isEmpty)
        manager.send()
        try await waitUntil { !manager.isResponding }
        manager.recordFeedback(.wrongValue)
        #expect(manager.feedback.count == 1)
        #expect(!manager.exportFeedback().contains("Dictated question"))
        #expect(!manager.exportFeedback().contains("Response 1"))
        manager.deleteFeedback()
        #expect(manager.feedback.isEmpty)
    }

    @MainActor
    private final class TestSpeechInput: SBJSpeechInput {
        func recognize() async throws -> String { "Dictated question" }
        func finish() {}
        func cancel() {}
    }
}
