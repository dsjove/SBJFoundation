import Foundation
import Testing
@testable import SBJStructuredAI

@Suite @MainActor
struct SBJAssistantCompletionTests {
	@Test func unknownOccupancyRollsOverWithExplicitHistoryOmission() async throws {
		let provider = ControlledProvider()
		let assistant = SBJAssistant<Void>(host: .init(), configuration: .testFixture(model: .provider(provider)))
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
		let assistant = SBJAssistant<Void>(host: .init(), configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("First")
		try await assistant.send("Second")
		#expect(provider.sessions.count == 2)
		#expect(assistant.messages.map(\.text) == ["First", "Completed", "Second", "Completed"])
		let replacement = try #require(provider.sessions.last?.inputs.first)
		#expect(!replacement.messages.contains { if case .historicalTurn = $0 { return true }; return false })
		#expect(replacement.messages.contains { if case .context(let text) = $0 { return text.contains("omitted") }; return false })
	}

	@Test func nativeHistoryRecoveryReusesIdleSessionForOneReducedRetry() async throws {
		let provider = ControlledProvider()
		provider.supportsHistoryReset = true
		provider.responseScript = { _, exchange, _ in
			if exchange == 2 { throw SBJAIError.contextLimit }
			return .text("Completed")
		}
		let assistant = SBJAssistant<Void>(host: .init(), configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("First")
		try await assistant.send("Follow up")
		let session = try #require(provider.sessions.first)
		#expect(provider.sessions.count == 1)
		#expect(session.historyResets == 1)
		#expect(session.prewarms == 1)
		#expect(session.exchanges == 3)
		let retry = try #require(session.inputs.last)
		#expect(!retry.messages.contains { if case .historicalTurn = $0 { return true }; return false })
		#expect(retry.messages.contains { if case .context(let text) = $0 { return text.contains("omitted") }; return false })
	}

	@Test func diagnosticsAreOptInAndRatingsSurviveManagerReplacement() async throws {
		let provider = ControlledProvider()
		let assistant = SBJAssistant<Void>(host: .init(), configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("Private prompt")
		let original = try #require(provider.sessions.first)
		original.failResponse = true
		await #expect(throws: ControlledProvider.Failure.response) { try await assistant.send("Private failure") }
		#expect(assistant.diagnostics.events.isEmpty)
		assistant.diagnostics.isEnabled = true
		try await assistant.send("Replacement prompt")
		let first = SBJAssistantViewModel(assistant: assistant, options: .testFixture(hasFeedbackDialog: true))
		let target = try #require(first.feedbackTarget)
		first.recordFeedback(.wrongValue, messageID: target.id)
		#expect(first.feedback.count == 1)
		#expect(first.feedback.first?.messageID == target.id)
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
		#expect(first.feedbackTarget == nil)
		first.recordFeedback(.wrongValue)
		first.recordFeedback(.wrongValue, messageID: target.id)
		#expect(first.feedback.count == 1)
		let second = SBJAssistantViewModel(assistant: assistant, options: .testFixture(hasFeedbackDialog: true))
		#expect(second.feedback.count == 1)
		#expect(second.feedback.first?.messageID == target.id)
		assistant.diagnostics.isEnabled = false
		#expect(assistant.diagnostics.events.isEmpty)
		#expect(second.feedback.count == 1)
		second.deleteFeedback()
		#expect(first.feedback.isEmpty)
	}

	@Test func exportedRatingsCorrelateWithCompletedTurnsAcrossReset() async throws {
		let provider = ControlledProvider()
		let assistant = SBJAssistant<Void>(host: .init(), configuration: .testFixture(model: .provider(provider)))
		let manager = SBJAssistantViewModel(assistant: assistant, options: .testFixture(hasFeedbackDialog: true))
		try await assistant.send("First private question")
		let first = try #require(manager.feedbackTarget)
		manager.recordFeedback(.helpful, messageID: first.id)
		try await assistant.send("Second private question")
		let second = try #require(manager.feedbackTarget)
		manager.recordFeedback(.wrongIntent, messageID: second.id)
		#expect(provider.sessions.count == 1)
		try assistant.reset()
		try await assistant.send("Third private question")
		let third = try #require(manager.feedbackTarget)
		manager.recordFeedback(.helpful, messageID: third.id)
		#expect(provider.sessions.count == 2)

		let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
		let exported = manager.exportFeedback()
		let ratings = try decoder.decode([SBJAssistantFeedback].self, from: Data(exported.utf8))
		#expect(ratings.map(\.messageID) == [first.id, second.id, third.id])
		#expect(!exported.contains("private question"))
		#expect(!exported.contains("Response 1"))
		let events = assistant.audit().events
		var conversations: Set<UUID> = []
		for rating in ratings {
			let index = try #require(events.firstIndex { $0.kind == .assistantOutput && $0.payload.hasPrefix("Completed assistant message ID: \(rating.messageID)") })
			let link = events[index]
			let turn = try #require(link.turnID)
			conversations.insert(link.conversationID)
			#expect(events.contains { $0.kind == .userInput && $0.turnID == turn && $0.conversationID == link.conversationID })
			#expect(events.contains { $0.kind == .modelOutput && $0.turnID == turn && $0.conversationID == link.conversationID })
			let registration = try #require(events[..<index].last { $0.kind == .sessionConfiguration && $0.conversationID == link.conversationID })
			let preparation = try #require(events[..<index].last {
				$0.kind == .registrationCandidate && $0.conversationID == link.conversationID &&
				$0.payload.hasPrefix("Prepared registration candidate") && registration.payload.contains($0.id.uuidString)
			})
			#expect(preparation.turnID != nil)
			#expect(events[..<index].contains { $0.payload.contains("Requested communication: native typed tools") && $0.payload.contains("Tooling: canonical") })
		}
		#expect(conversations.count == 2)
	}

}
