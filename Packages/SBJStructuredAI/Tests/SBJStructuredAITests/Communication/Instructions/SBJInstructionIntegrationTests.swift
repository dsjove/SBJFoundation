import Testing
import SBJStructuredAI

@Suite @MainActor
struct SBJInstructionIntegrationTests {
    @Test func configuredGuidanceReachesSessionWithoutHostAccess() async throws {
        let provider = ControlledProvider()
        let guidance = "Use the consumer's vocabulary for inventory."
        let assistant = SBJAssistant<String>(host: .init(read: {
            Issue.record("Instruction composition accessed the host")
            return nil
        }), configuration: .init(model: .provider(provider), domainInstructions: guidance))
        try await assistant.prepare()
        #expect(provider.sessions.isEmpty)
        try await assistant.send("Hello")
        try await assistant.send("Continue")
        let session = try #require(provider.sessions.first)
        #expect(session.instructions.contains(guidance))
        #expect(provider.sessions.count == 1)
        #expect(session.exchanges == 2)
        try assistant.reset()
        try await assistant.send("Hello again")
        #expect(provider.sessions.count == 2)
        #expect(provider.sessions.last?.instructions == session.instructions)
    }

	@Test func naturalConversationPolicyReachesTextOnlySession() async throws {
		let provider = ControlledProvider()
		let enabled = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider)))
		let focused = SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider), enablesNaturalConversation: false))
		try await enabled.send("Hello")
		try await focused.send("Hello")
		let natural = try #require(provider.configurations.first)
		let restricted = try #require(provider.configurations.last)
		#expect(natural.instructions.contains("general conversation without tools"))
		#expect(!restricted.instructions.contains("general conversation without tools"))
		#expect(restricted.instructions.contains("Focus on application-related requests"))
		#expect(natural.tools.isEmpty && restricted.tools.isEmpty)
		#expect(enabled.audit().events.contains { $0.payload.contains("Natural conversation: true") })
		#expect(focused.audit().events.contains { $0.payload.contains("Natural conversation: false") })
	}

    @Test func verbosityChangesDeliveredInstructions() async throws {
        let provider = ControlledProvider()
        let concise = SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .provider(provider), verbosity: .concise))
        let detailed = SBJAssistant<Void>(host: .init(read: { nil }), configuration: .init(model: .provider(provider), verbosity: .detailed))
        try await concise.send("Hello")
        try await detailed.send("Hello")
        #expect(provider.sessions.count == 2)
        #expect(provider.sessions.first?.instructions != provider.sessions.last?.instructions)
    }
}
