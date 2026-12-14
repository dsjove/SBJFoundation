import Foundation
import Testing
@testable import SBJStructuredAI

@Suite @MainActor
struct SBJAssistantCompletionTests {
    @Test func unknownOccupancyRollsOverWithExplicitHistoryOmission() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        for index in 0..<13 { try await assistant.send("Question \(index)") }
        #expect(provider.sessions.count == 2)
        let replacement = try #require(provider.sessions.last?.inputs.first)
        let prior = replacement.messages.compactMap { message -> String? in
            if case .historicalTurn(let user, _) = message { return user }; return nil
        }
        #expect(prior == (4..<12).map { "Question \($0)" })
        #expect(replacement.messages.contains { if case .context(let text) = $0 { return text.contains("4 completed turns") }; return false })
        #expect(assistant.messages.count == 26)
    }

    @Test func textOnlyContextLimitRetriesOnceWithoutUncertainHistory() async throws {
        let provider = ControlledProvider()
        provider.responseScript = { session, exchange, _ in
            if session == 0 && exchange == 2 { throw SBJAIError.contextLimit }
            return .text("Completed")
        }
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        try await assistant.send("First")
        try await assistant.send("Second")
        #expect(provider.sessions.count == 2)
        #expect(assistant.messages.map(\.text) == ["First", "Completed", "Second", "Completed"])
        let replacement = try #require(provider.sessions.last?.inputs.first)
        #expect(!replacement.messages.contains { if case .historicalTurn = $0 { return true }; return false })
        #expect(replacement.messages.contains { if case .context(let text) = $0 { return text.contains("omitted") }; return false })
    }

    @Test func diagnosticsAreOptInAndRatingsSurviveManagerReplacement() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        try await assistant.send("Private prompt")
        let original = try #require(provider.sessions.first)
        original.failResponse = true
        await #expect(throws: ControlledProvider.Failure.response) { try await assistant.send("Private failure") }
        #expect(assistant.diagnostics.events.isEmpty)
        assistant.diagnostics.isEnabled = true
        try await assistant.send("Replacement prompt")
        let replacement = try #require(provider.sessions.last)
        replacement.failResponse = true
        await #expect(throws: ControlledProvider.Failure.response) { try await assistant.send("Sensitive retry") }
        let diagnostic = try #require(assistant.diagnostics.events.last)
        #expect(diagnostic.code == .requestFailed)
        #expect(diagnostic.outcome == .failed)
        let exported = try assistant.diagnostics.exportJSON()
        #expect(!exported.contains("Sensitive retry"))
        #expect(!exported.contains("Private prompt"))
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode([SBJAssistantDiagnosticEvent].self, from: Data(exported.utf8))
        #expect(decoded.map(\.id) == [diagnostic.id])
        let first = SBJAssistantViewModel(assistant: assistant, options: .init(hasFeedbackDialog: true))
        first.recordFeedback(.wrongValue)
        let second = SBJAssistantViewModel(assistant: assistant, options: .init(hasFeedbackDialog: true))
        #expect(second.feedback.count == 1)
        assistant.diagnostics.isEnabled = false
        #expect(assistant.diagnostics.events.isEmpty)
        #expect(second.feedback.count == 1)
        second.deleteFeedback()
        #expect(first.feedback.isEmpty)
    }
}
