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

	@Test func conversationSearchIsOptIn() {
		#expect(!SBJAssistantViewOptions().hasSearch)
		#expect(!SBJAssistantViewOptions(showsAudit: true).hasSearch)
		#expect(SBJAssistantViewOptions(hasSearch: true).hasSearch)
	}

    @Test func promptHistoryAndConversationFilter() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant)
        await manager.prepare()
        for prompt in ["First question", "Second question"] {
            manager.draft = prompt
            manager.send()
            try await waitUntil { !manager.isResponding }
        }
        manager.draft = "unfinished"
        manager.recallPreviousPrompt()
        #expect(manager.draft == "Second question")
        manager.recallPreviousPrompt()
        #expect(manager.draft == "First question")
        #expect(!manager.canRecallPreviousPrompt)
        manager.recallNextPrompt()
        #expect(manager.draft == "Second question")
        manager.recallNextPrompt()
        #expect(manager.draft == "unfinished")
        #expect(!manager.canRecallNextPrompt)
        manager.recallPreviousPrompt()
        manager.draft = "edited recall"
        #expect(!manager.canRecallNextPrompt)
        manager.recallPreviousPrompt()
        manager.recallNextPrompt()
        #expect(manager.draft == "edited recall")
        let original = manager.messages.map(\.id)
        #expect(manager.matchingMessages(" FIRST ").map(\.text) == ["First question"])
        #expect(manager.matchingMessages(" ").map(\.id) == original)
        #expect(manager.matchingMessages("not in conversation").isEmpty)
        #expect(manager.messages.map(\.id) == original)
        let audit = manager.audit()
        let matching = audit.matchingEvents("first question")
        #expect(!matching.isEmpty)
        #expect(matching.allSatisfy { $0.payload.localizedStandardContains("first question") })
        #expect(audit.matchingEvents("").map(\.id) == audit.events.map(\.id))
        manager.reset()
        #expect(!manager.canRecallPreviousPrompt)
        #expect(!manager.canRecallNextPrompt)
    }

    @Test func applicationStatusIsTranscriptOnlyAndDoesNotReplaceFeedbackTarget() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant, options: .init(hasFeedbackDialog: true))
        assistant.appendStatus("  ")
        #expect(manager.messages.isEmpty)
        assistant.appendStatus("Host connected")
        #expect(manager.messages.map(\.role) == [.status])
        #expect(provider.sessions.isEmpty)
        try await assistant.send("First")
        let session = try #require(provider.sessions.first)
        let reply = try #require(manager.feedbackTarget)
        assistant.appendStatus("Host observed a change")
        #expect(manager.feedbackTarget?.id == reply.id)
        #expect(manager.exportTranscript().contains("Host observed a change"))
        #expect(manager.matchingMessages("observed").map(\.role) == [.status])
        session.suspendResponse = true
        manager.draft = "Second"
        manager.send()
        defer { session.resumeResponse() }
        try await waitUntil { session.isResponding }
        assistant.appendStatus("Host changed during turn")
        #expect(manager.messages.last?.role == .status)
        session.resumeResponse()
        try await waitUntil { !manager.isResponding }
        #expect(manager.messages.map(\.role) == [.status, .user, .assistant, .status, .user, .status, .assistant])
        #expect(session.exchanges == 2)
        #expect(session.inputs.allSatisfy { input in
            !String(reflecting: input.messages).contains("Host observed a change") &&
            !String(reflecting: input.messages).contains("Host connected") &&
            !String(reflecting: input.messages).contains("Host changed during turn")
        })
        manager.reset()
        #expect(manager.messages.isEmpty)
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
        let beforeReset = manager.audit().events
        let previousConversation = try #require(beforeReset.last?.conversationID)
        manager.reset()
        #expect(assistant.messages.isEmpty)
        #expect(manager.exportTranscript().isEmpty)
        let afterReset = manager.audit().events
        #expect(Array(afterReset.prefix(beforeReset.count)).map(\.id) == beforeReset.map(\.id))
        #expect(afterReset.last?.conversationID != previousConversation)
        manager.draft = "Fresh"
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(manager.messages.map(\.text) == ["Fresh", "Response 1"])
        #expect(provider.sessions.count == 2)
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
        #expect(!manager.messages.contains { $0.role == .error })
    }
    @Test func provisionalTextIsNotACompletedMessageAndSynchronizeRejectsLateResponse() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider), streamsResponses: true))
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
        #expect(assistant.progress == .responding)
        #expect(manager.progressTitle == manager.vocabulary.responding.title)
        #expect(!manager.exportTranscript().contains("Incomplete"))
        manager.synchronize()
        #expect(manager.provisionalText == nil)
        #expect(assistant.progress == nil)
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

    @Test func feedbackInspectorRejectsStaleTargets() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant, options: .init(hasFeedbackDialog: true))
        #expect(manager.feedbackTarget == nil)
        try await assistant.send("First")
        let first = try #require(manager.feedbackTarget)
        manager.recordFeedback(.helpful, messageID: first.id)
        #expect(manager.feedback.last?.messageID == first.id)
        try await assistant.send("Second")
        let second = try #require(manager.feedbackTarget)
        #expect(second.id != first.id)
        manager.recordFeedback(.wrongValue, messageID: first.id)
        #expect(manager.feedback.count == 1)
        manager.recordFeedback(.wrongValue, messageID: second.id)
        #expect(manager.feedback.last?.messageID == second.id)
        manager.reset()
        #expect(manager.feedbackTarget == nil)
        let count = manager.feedback.count
        manager.recordFeedback(.helpful, messageID: second.id)
        #expect(manager.feedback.count == count)
    }

    @Test func speechIncludesFormattedErrorsWithoutRecursivePlayback() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let output = RecordingSpeechOutput()
        let manager = SBJAssistantViewModel(assistant: assistant, speechOutput: output,
                                            displayError: { "Application: " + $0 })
        manager.speaksResponses = true
        manager.draft = "First"
        manager.send()
        try await waitUntil { !manager.isResponding && output.texts.count == 1 }
        #expect(output.texts == ["Response 1"])
        let session = try #require(provider.sessions.first)
        session.failResponse = true
        output.fail = true
        manager.draft = "Failed"
        manager.send()
        try await waitUntil { !manager.isResponding && manager.messages.filter { $0.role == .error }.count == 2 }
        let failure = try #require(manager.messages.first { $0.role == .error })
        #expect(output.texts == ["Response 1", manager.displayText(for: failure)])
        await Task.yield()
        #expect(output.texts.count == 2)
    }

    @MainActor
    private final class RecordingSpeechOutput: SBJSpeechOutput {
        private(set) var texts: [String] = []
        var fail = false
        func speak(_ text: String) async throws {
            texts.append(text)
            if fail { throw ControlledSpeechInput.Failure.permission }
        }
        func cancel() {}
    }

    @Test func returnedFailureEntersConversationOnceAndIsNotRestored() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant, options: .init(hasFeedbackDialog: true),
                                            displayError: { "Application: " + $0 })
        try await assistant.send("Successful")
        let initial = try #require(provider.sessions.first)
        initial.failResponse = true
        let stream = assistant.events()
        manager.draft = "Failed"
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(manager.messages.map(\.role) == [.user, .assistant, .user, .error])
        let failure = try #require(manager.messages.last)
        #expect(manager.displayText(for: failure) == "Application: " + failure.text)
        #expect(manager.exportTranscript().contains(manager.displayText(for: failure)))
        var iterator = stream.makeAsyncIterator()
        // Initial availability, activity, progress and provisional snapshots precede the turn.
        var observedErrors: [UUID] = []
        var communicated = false
        while let event = await iterator.next() {
            if case .message(let message) = event, message.role == .error { observedErrors.append(message.id) }
            if case .activityChanged(.communicating) = event { communicated = true }
            if case .activityChanged(.idle) = event, communicated { break }
        }
        #expect(observedErrors == [failure.id])
        assistant.recordFeedback(.wrongValue, messageID: failure.id)
        #expect(assistant.feedback.isEmpty)
        #expect(manager.feedbackTarget == nil)
        manager.recordFeedback(.wrongValue)
        manager.recordFeedback(.wrongValue, messageID: manager.messages[1].id)
        #expect(assistant.feedback.isEmpty)
        // Custom presenters can still explicitly rate an earlier completed answer.
        assistant.recordFeedback(.wrongValue, messageID: manager.messages[1].id)
        #expect(assistant.feedback.first?.messageID == manager.messages[1].id)
        let replacementManager = SBJAssistantViewModel(assistant: assistant)
        #expect(replacementManager.messages.last?.id == failure.id)
        manager.draft = "Retry"
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(manager.messages.map(\.role) == [.user, .assistant, .user, .error, .user, .assistant])
        let input = try #require(provider.sessions.last?.inputs.first)
        let restored = input.messages.compactMap { message -> String? in
            if case .historicalTurn(let user, _) = message { return user }
            return nil
        }
        #expect(restored == ["Successful"])
        manager.reset()
        #expect(manager.messages.isEmpty)
    }

    @Test func obsoleteProviderFailureCannotEnterResetConversation() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant)
        try await assistant.send("First")
        let old = try #require(provider.sessions.first)
        old.suspendResponse = true
        old.failResponse = true
        manager.draft = "Discarded"
        manager.send()
        defer { old.resumeResponse() }
        try await waitUntil { old.isResponding }
        manager.reset()
        old.resumeResponse()
        manager.draft = "Replacement"
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(manager.messages.map(\.text) == ["Replacement", "Response 1"])
        #expect(!manager.messages.contains { $0.role == .error })
    }

    @Test func primaryActionTracksDraftAndAvailabilityIndependently() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let manager = SBJAssistantViewModel(assistant: assistant,
            options: .init(hasMicrophoneToggle: true), speechInput: TestSpeechInput())
        #expect(manager.primaryAction == .dictate)
        #expect(manager.canPerformPrimaryAction)
        manager.draft = "Question"
        #expect(manager.primaryAction == .send)
        provider.availability = .unavailable
        manager.refreshAvailability()
        #expect(manager.primaryAction == .send)
        #expect(!manager.canPerformPrimaryAction)
        manager.performPrimaryAction()
        #expect(manager.draft == "Question")
        #expect(manager.messages.isEmpty)
        manager.draft = " \n"
        #expect(manager.primaryAction == .dictate)
        #expect(!manager.canPerformPrimaryAction)
        provider.availability = .ready
        manager.refreshAvailability()
        #expect(manager.canPerformPrimaryAction)
        manager.draft = "Question"
        manager.performPrimaryAction()
        #expect(manager.primaryAction == .stop)
        try await waitUntil { !manager.isResponding }
        #expect(manager.primaryAction == .dictate)
        #expect(manager.messages.map(\.role) == [.user, .assistant])
    }

    @Test func dictationStartupFinishCancellationAndFailure() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
        let input = ControlledSpeechInput()
        let manager = SBJAssistantViewModel(assistant: assistant,
            options: .init(hasMicrophoneToggle: true), speechInput: input)
        manager.performPrimaryAction()
        #expect(manager.dictationState == .starting)
        #expect(manager.primaryAction == .startingDictation)
        #expect(!manager.canPerformPrimaryAction)
        try await waitUntil { input.hasStarted }
        defer { input.complete(.success("Late")) }
        manager.finishDictation()
        #expect(input.finishes == 0)
        input.recording()
        #expect(manager.dictationState == .recording)
        #expect(manager.primaryAction == .finishDictation)
        manager.performPrimaryAction()
        #expect(manager.dictationState == .finishing)
        #expect(manager.primaryAction == .finishingDictation)
        #expect(!manager.canPerformPrimaryAction)
        manager.performPrimaryAction()
        #expect(input.finishes == 1)
        input.complete(.success("Editable"))
        try await waitUntil { !manager.isListening }
        #expect(manager.draft == "Editable")
        #expect(manager.primaryAction == .send)
        #expect(manager.messages.isEmpty)
        manager.draft = ""
        manager.performPrimaryAction()
        try await waitUntil { input.hasStarted }
        manager.cancelDictation()
        input.recording()
        input.complete(.success("Discard"))
        await Task.yield()
        #expect(manager.draft.isEmpty)
        #expect(manager.dictationState == .idle)
        manager.performPrimaryAction()
        try await waitUntil { input.hasStarted }
        input.complete(.failure(ControlledSpeechInput.Failure.permission))
        try await waitUntil { !manager.isListening }
        #expect(manager.messages.map(\.role) == [.error])
        #expect(manager.primaryAction == .dictate)
        manager.performPrimaryAction()
        try await waitUntil { input.hasStarted }
        manager.reset()
        input.complete(.failure(ControlledSpeechInput.Failure.permission))
        await Task.yield()
        #expect(manager.messages.isEmpty)
        #expect(manager.draft.isEmpty)
    }

    @Test func expandedEditorDictationAppendsAndCancellationPreservesDraft() async throws {
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(ControlledProvider())))
        let input = ControlledSpeechInput()
        let manager = SBJAssistantViewModel(assistant: assistant,
            options: .init(hasMicrophoneToggle: true), speechInput: input)
        manager.draft = "Existing draft"
        #expect(manager.primaryAction == .send)
        manager.startDictation()
        try await waitUntil { input.hasStarted }
        input.recording()
        manager.finishDictation()
        input.complete(.success("more text"))
        try await waitUntil { !manager.isListening }
        #expect(manager.draft == "Existing draft more text")
        #expect(manager.messages.isEmpty)
        manager.startDictation()
        try await waitUntil { input.hasStarted }
        manager.cancelDictation()
        input.complete(.success("discarded"))
        await Task.yield()
        #expect(manager.draft == "Existing draft more text")
        #expect(manager.messages.isEmpty)
        manager.startDictation()
        try await waitUntil { input.hasStarted }
        input.complete(.failure(ControlledSpeechInput.Failure.permission))
        try await waitUntil { !manager.isListening }
        #expect(manager.draft == "Existing draft more text")
        #expect(manager.messages.map(\.role) == [.error])
    }

    @MainActor
    private final class ControlledSpeechInput: SBJSpeechInput {
        enum Failure: Error { case permission }
        private var waiter: CheckedContinuation<String, Error>?
        private var onRecording: (@MainActor () -> Void)?
        var hasStarted: Bool { waiter != nil }
        private(set) var finishes = 0
        func recognize(onRecording: @escaping @MainActor () -> Void) async throws -> String {
            self.onRecording = onRecording
            return try await withCheckedThrowingContinuation { waiter = $0 }
        }
        func recording() { onRecording?() }
        func complete(_ result: Result<String, Error>) {
            let continuation = waiter
            waiter = nil
            onRecording = nil
            continuation?.resume(with: result)
        }
        func finish() { finishes += 1 }
        // Deliberately leave the continuation pending to exercise late results.
        func cancel() {}
    }

    @MainActor
    private final class TestSpeechInput: SBJSpeechInput {
        func recognize(onRecording: @escaping @MainActor () -> Void) async throws -> String {
            onRecording()
            return "Dictated question"
        }
        func finish() {}
        func cancel() {}
    }
}
