import Foundation
import Observation
import Testing
@testable import SBJStructuredAI

@Suite @MainActor
struct SBJLifecycleTests {
    private func makeAssistant(_ provider: ControlledProvider) -> SBJAssistant<String> {
        SBJAssistant(host: .init(read: {
            Issue.record("Model lifecycle accessed the host")
            return nil
        }), configuration: .init(model: .provider(provider)))
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        throw SBJAIError.operationInProgress
    }

    @Test func preparationSessionReuseAndReset() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        try await assistant.prepare()
        try await assistant.prepare()
        #expect(provider.preparations == 1)
        #expect(provider.sessions.isEmpty)
        #expect(try await assistant.contextCapacity() == 4096)
        #expect(try await assistant.tokenCount(for: "hello") == nil)
        try await assistant.send("Hello")
        try await assistant.send("Continue")
        #expect(provider.sessions.count == 1)
        #expect(provider.sessions.first?.prewarms == 1)
        #expect(provider.sessions.first?.exchanges == 2)
        #expect(provider.sessions.first?.instructions.isEmpty == false)
        #expect(assistant.messages.last?.text == "Response 2")
        try assistant.reset()
        #expect(assistant.messages.isEmpty)
        try await assistant.send("New conversation")
        #expect(provider.preparations == 1)
        #expect(provider.sessions.count == 2)
        #expect(assistant.messages.last?.text == "Response 1")
    }

    @Test func conversationPublishesObservationChanges() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        defer { continuation.finish() }
        withObservationTracking {
            _ = assistant.messages
        } onChange: {
            continuation.yield(())
        }
        try await assistant.send("Hello")
        continuation.finish()
        var iterator = stream.makeAsyncIterator()
        let observed: Void? = await iterator.next()
        #expect(observed != nil)
        #expect(assistant.messages.count == 2)
    }

    @Test func concurrentPreparationSharesLoad() async throws {
        let provider = ControlledProvider()
        provider.suspendPreparation = true
        let assistant = makeAssistant(provider)
        let first = Task { try await assistant.prepare() }
        defer { provider.resumePreparation() }
        try await waitUntil { provider.isPreparing }
        let second = Task { try await assistant.prepare() }
        await Task.yield()
        provider.resumePreparation()
        try await first.value
        try await second.value
        #expect(provider.preparations == 1)
        #expect(assistant.activity == .idle)
    }

    @Test func failedPreparationCanRetry() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        provider.failPreparation = true
        await #expect(throws: ControlledProvider.Failure.preparation) { try await assistant.prepare() }
        provider.failPreparation = false
        try await assistant.prepare()
        #expect(provider.preparations == 2)
    }

    @Test func cancelledResponseCannotEnterReplacementConversation() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        try await assistant.send("First")
        let old = try #require(provider.sessions.first)
        old.suspendResponse = true
        let pending = Task { try await assistant.send("Cancelled") }
        defer { old.resumeResponse() }
        try await waitUntil { old.isResponding }
        await #expect(throws: SBJAIError.operationInProgress) { try await assistant.send("Overlap") }
        try assistant.reset()
        try await assistant.send("Replacement")
        old.resumeResponse()
        await #expect(throws: CancellationError.self) { try await pending.value }
        #expect(assistant.messages.map(\.text) == ["Replacement", "Response 1"])
        #expect(provider.sessions.count == 2)
        #expect(assistant.activity == .idle)
    }

    @Test func timeoutReleasesCallerAndPreservesMeasurementsDespiteSuspendedProvider() async throws {
        let provider = ControlledProvider()
        let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(
            model: .provider(provider), resourceLimits: .init(turnTimeoutSeconds: 1)))
        try await assistant.send("First")
        let old = try #require(provider.sessions.first)
        old.suspendResponse = true
        let pending = Task { try await assistant.send("Timeout") }
        defer { old.resumeResponse() }
        try await waitUntil { old.isResponding }
        #expect(assistant.progress == .thinking)
        await #expect(throws: SBJAIError.turnTimeout) { try await pending.value }
        #expect(assistant.progress == nil)
        #expect(old.isResponding)
        #expect(assistant.activity == .idle)
        let cancelledTurn = try #require(assistant.audit().events.last { $0.kind == .userInput }?.turnID)
        #expect(assistant.audit().events.contains { $0.turnID == cancelledTurn && $0.kind == .resourceMeasurement && $0.payload.contains("controlledBeforeResponse: 123") })
        try await assistant.send("Replacement")
        old.resumeResponse()
        await Task.yield()
        #expect(assistant.messages.last?.text == "Response 1")
        #expect(provider.sessions.count == 2)
    }

    @Test func cancelDuringPreparationReleasesCaller() async throws {
        let provider = ControlledProvider()
        provider.suspendPreparation = true
        let assistant = makeAssistant(provider)
        let pending = Task { try await assistant.send("Cancelled during preparation") }
        defer { provider.resumePreparation() }
        try await waitUntil { provider.isPreparing }
        #expect(assistant.progress == .preparingModel)
        assistant.cancel()
        await #expect(throws: CancellationError.self) { try await pending.value }
        #expect(provider.isPreparing)
        #expect(provider.sessions.isEmpty)
        #expect(assistant.progress == nil)
        #expect(assistant.activity == .idle)
    }

    @Test func failedResponseInvalidatesSession() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        try await assistant.send("First")
        let first = try #require(provider.sessions.first)
        first.failResponse = true
        await #expect(throws: ControlledProvider.Failure.response) { try await assistant.send("Fail") }
        try await assistant.send("Retry")
        #expect(provider.sessions.count == 2)
        #expect(provider.preparations == 1)
    }

    @Test func availabilityPreventsInference() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        provider.availability = .unavailable
        #expect(assistant.availability == .unavailable)
        await #expect(throws: SBJAIError.modelUnavailable(.unavailable)) { try await assistant.prepare() }
        #expect(provider.preparations == 0)
        let disabled = SBJAssistant(host: SBJAIHost<String>(read: { nil }), configuration: .init(model: .provider(provider), isEnabled: false))
        #expect(disabled.availability == .disabled)
        await #expect(throws: SBJAIError.modelUnavailable(.disabled)) { try await disabled.prepare() }
        #expect(provider.preparations == 0)
    }
    @Test func replacementRestoresOnlyCompletedTurnsAndAuditsActualInput() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        try await assistant.send("Completed question")
        let initial = try #require(provider.sessions.first)
        initial.failResponse = true
        await #expect(throws: ControlledProvider.Failure.response) { try await assistant.send("Failed question") }
        try await assistant.send("Follow up")
        let replacement = try #require(provider.sessions.last)
        let input = try #require(replacement.inputs.first)
        #expect(input.messages.count == 2)
        guard case .historicalTurn(let user, let answer) = input.messages.first,
              case .user(let current) = input.messages.last else {
            Issue.record("Expected one completed turn and current user request"); return
        }
        #expect(user == "Completed question")
        #expect(answer == "Response 1")
        #expect(current == "Follow up")
        let events = assistant.audit().events
        let lastInput = try #require(events.last { $0.kind == .modelInput })
        let lastOutput = try #require(events.last { $0.kind == .modelOutput })
        #expect(lastInput.exchangeID != nil)
        #expect(lastInput.exchangeID == lastOutput.exchangeID)
        let completedUser = try #require(events.first { $0.kind == .userInput && $0.payload == "Completed question" })
        let failedUser = try #require(events.first { $0.kind == .userInput && $0.payload == "Failed question" })
        #expect(lastInput.payload.contains(completedUser.id.uuidString))
        #expect(!lastInput.payload.contains(failedUser.id.uuidString))
        #expect(events.contains { $0.kind == .sessionConfiguration && $0.exchangeID == lastInput.exchangeID })
    }

	@Test func textOnlyRegistrationUsesAssistantConfiguration() async throws {
		for mode in [SBJAICommunication.autonomous, .guided] {
			for streams in [false, true] {
				let provider = ControlledProvider()
				let assistant = SBJAssistant<Void>(host: .init(), configuration: .init(
					model: .provider(provider), communication: mode, streamsResponses: streams,
					resourceLimits: .init(maximumResponseTokens: 321, maximumGuidedCorrectionAttempts: 4)))
				try await assistant.send("Hello")
				let registration = try #require(provider.configurations.first)
				#expect(registration.communication == mode)
				#expect(registration.streamsResponses == streams)
				#expect(registration.maximumResponseTokens == 321)
				#expect(registration.maximumGuidedCorrectionAttempts == 4)
				#expect(registration.tools.isEmpty)
				#expect(assistant.audit().events.contains { $0.payload.contains("Streams responses: \(streams)") })
			}
		}
	}

    @Test func sessionCompatibilityIncludesRegistrationAndContextIdentity() async throws {
        let provider = ControlledProvider()
        let model = SBJModelLifecycle(configuration: .init(model: .provider(provider)))
        let session = SBJSessionLifecycle(model: model)
        let input = SBJAIModelInput(messages: [.user("question")])
        let tool = SBJAIToolDefinition(name: "discover", description: "Discovery", schema: Data([1, 2]))
        let registration = SBJAIProviderSessionConfiguration(instructions: "role", tools: [tool], communication: .autonomous, streamsResponses: true, maximumResponseTokens: 768, maximumGuidedCorrectionAttempts: 2)
        let first = SBJSessionIdentity(configuration: registration, capabilities: [.staticDiscovery], catalogNamespace: "catalog", initialContextIdentity: "first")
        let second = SBJSessionIdentity(configuration: registration, capabilities: [.staticDiscovery], catalogNamespace: "catalog", initialContextIdentity: "second")
        let third = SBJSessionIdentity(configuration: .init(instructions: "role", tools: [], communication: .autonomous, streamsResponses: true, maximumResponseTokens: 768, maximumGuidedCorrectionAttempts: 2), capabilities: [], catalogNamespace: nil, initialContextIdentity: nil)
		let fourth = SBJSessionIdentity(configuration: .init(instructions: "role", tools: [], communication: .autonomous,
			streamsResponses: false, maximumResponseTokens: 768, maximumGuidedCorrectionAttempts: 2), capabilities: [], catalogNamespace: nil, initialContextIdentity: nil)
        for identity in [first, first, second, third, fourth] {
            _ = try await session.respond(to: input, identity: identity, history: [], observe: { _, _ in }, observeProvider: { _ in })
        }
        #expect(provider.sessions.count == 4)
        #expect(provider.sessions.first?.exchanges == 2)
        #expect(provider.configurations.first?.tools == [tool])
        #expect(provider.configurations.last?.tools.isEmpty == true)
    }

    @Test func providerObservationsAndExplicitMeasurementsAreJournaled() async throws {
        let provider = ControlledProvider()
        let assistant = makeAssistant(provider)
        _ = try await assistant.contextCapacity()
        _ = try await assistant.tokenCount(for: "text")
        try await assistant.send("Question")
        let events = assistant.audit().events
        let input = try #require(events.first { $0.kind == .providerInput })
        let output = try #require(events.first { $0.kind == .providerOutput })
        let exchange = try #require(input.exchangeID)
        #expect(exchange == output.exchangeID)
        #expect(input.payload.contains("Question"))
        #expect(output.payload == "Response 1")
        let completed = try #require(events.first { $0.kind == .modelOutput && $0.exchangeID == exchange })
        #expect(completed.payload.contains(output.id.uuidString))
        #expect(events.filter { $0.payload == output.payload }.count == 1)
        #expect(events.contains { $0.kind == .resourceMeasurement && $0.payload == "contextCapacity: 4096" && $0.exchangeID == nil })
        #expect(events.contains { $0.kind == .resourceMeasurement && $0.payload == "tokenCount: unknown" })
        #expect(events.filter { $0.kind == .resourceMeasurement && $0.turnID == input.turnID }.count == 1)
        #expect(events.contains { $0.kind == .resourceMeasurement && $0.payload.contains("controlledTokenCount: unknown") && $0.payload.contains(exchange.uuidString) && $0.exchangeID == nil })
    }

}
