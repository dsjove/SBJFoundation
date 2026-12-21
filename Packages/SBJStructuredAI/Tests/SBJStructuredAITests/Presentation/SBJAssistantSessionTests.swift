import Foundation
import Testing
import SBJStructuredAI

@Suite("Retained assistant acquisition and presentation lifecycle") @MainActor
struct SBJAssistantSessionTests {
    private func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<600 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        throw SBJAIError.operationInProgress
    }

    @Test func prewarmAndPresentationAcquireOnceAndRetainConversation() async throws {
        let provider = ControlledProvider()
        provider.suspendPreparation = true
        let session = SBJAssistantSession<Void>()
        var acquisitions = 0
        let factory: SBJAssistantSession<Void>.Acquire = {
            acquisitions += 1
            await Task.yield()
            return SBJAssistant(host: .init(), configuration: .init(model: .provider(provider)))
        }
        session.prewarm(factory)
        session.acquire(factory)
        session.prewarm(factory)
        defer { provider.resumePreparation(); session.stop() }
        try await waitUntil { provider.isPreparing }
        let manager = try #require(session.viewModel)
        #expect(manager.activity == .preparing)
        #expect(acquisitions == 1)
        #expect(provider.preparations == 1)
        #expect(provider.sessions.isEmpty)
        #expect(manager.messages.isEmpty)
        provider.resumePreparation()
        try await waitUntil { manager.activity == .idle }
        await manager.prepare()
        manager.draft = "Hello"
        manager.send()
        try await waitUntil { !manager.isResponding }
        let ids = manager.messages.map(\.id)
        #expect(manager.messages.map(\.text) == ["Hello", "Response 1"])
        manager.draft = "Unsubmitted draft"
        session.stop()
        session.acquire(factory)
        #expect(session.viewModel === manager)
        #expect(manager.messages.map(\.id) == ids)
        #expect(manager.draft == "Unsubmitted draft")
        #expect(acquisitions == 1)
        #expect(provider.preparations == 1)
    }

    @Test func acquisitionFailureRequiresRetryAndDoesNotReplaceAcquiredManager() async throws {
        let provider = ControlledProvider()
        let session = SBJAssistantSession<Void>()
        var attempts = 0
        let factory: SBJAssistantSession<Void>.Acquire = {
            attempts += 1
            if attempts == 1 { throw ControlledProvider.Failure.preparation }
            return SBJAssistant(host: .init(), configuration: .init(model: .provider(provider)))
        }
        session.acquire(factory)
        try await waitUntil { if case .failed = session.state { return true }; return false }
        session.acquire(factory)
        #expect(attempts == 1)
        #expect(session.viewModel == nil)
        session.retry(factory)
        try await waitUntil { session.viewModel != nil }
        let manager = try #require(session.viewModel)
        session.retry(factory)
        #expect(session.viewModel === manager)
        #expect(attempts == 2)
        #expect(provider.preparations == 0)
        #expect(manager.messages.isEmpty)
    }

    @Test func unsupportedAcquisitionDoesNotLoop() async throws {
        let session = SBJAssistantSession<Void>()
        var attempts = 0
        let factory: SBJAssistantSession<Void>.Acquire = { attempts += 1; return nil }
        session.acquire(factory)
        try await waitUntil { if case .unsupported = session.state { return true }; return false }
        session.acquire(factory)
        session.retry(factory)
        #expect(attempts == 1)
        #expect(session.viewModel == nil)
    }

    @Test func preparationFailureRetainsManagerAndExplicitRetryRecovers() async throws {
        let provider = ControlledProvider()
        provider.failPreparation = true
        let session = SBJAssistantSession<Void>()
        var attempts = 0
        let factory: SBJAssistantSession<Void>.Acquire = {
            attempts += 1
            return SBJAssistant(host: .init(), configuration: .init(model: .provider(provider)))
        }
        session.prewarm(factory)
        try await waitUntil { session.viewModel?.preparationFailed == true }
        let manager = try #require(session.viewModel)
        manager.draft = "Retry question"
        #expect(!manager.canSend)
        let failure = try #require(manager.messages.last)
        #expect(failure.role == .error)
        #expect(manager.messages.count == 1)
        provider.failPreparation = false
        await manager.prepare()
        #expect(!manager.preparationFailed)
        #expect(manager.messages.map(\.id) == [failure.id])
        #expect(manager.canSend)
        #expect(provider.preparations == 2)
        #expect(session.viewModel === manager)
        #expect(attempts == 1)
        manager.send()
        try await waitUntil { !manager.isResponding }
        #expect(manager.messages.map(\.role) == [.error, .user, .assistant])
        #expect(manager.messages.dropFirst().map(\.text) == ["Retry question", "Response 1"])
    }

    @Test func synchronizationRejectsObsoletePreparationFailure() async throws {
        let provider = ControlledProvider()
        provider.suspendPreparation = true
        provider.failPreparation = true
        let session = SBJAssistantSession<Void>()
        session.prewarm { SBJAssistant(host: .init(), configuration: .init(model: .provider(provider))) }
        defer { provider.resumePreparation(); session.stop() }
        try await waitUntil { provider.isPreparing }
        let manager = try #require(session.viewModel)
        session.synchronize()
        provider.resumePreparation()
        try await waitUntil { manager.activity == .idle }
        #expect(!manager.preparationFailed)
        #expect(manager.messages.isEmpty)
        #expect(session.viewModel === manager)
        provider.failPreparation = false
        provider.suspendPreparation = false
        await manager.prepare()
        #expect(provider.preparations == 2)
        #expect(!manager.preparationFailed)
    }

    @Test func concurrentPreparationAwaitsTheSharedOperation() async throws {
        let provider = ControlledProvider()
        provider.suspendPreparation = true
        let manager = SBJAssistantViewModel(assistant: SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider))))
        let first = Task { @MainActor in await manager.prepare() }
        defer { provider.resumePreparation(); first.cancel(); manager.stop() }
        try await waitUntil { provider.isPreparing }
        var joined = false
        var completed = false
        let second = Task { @MainActor in
            joined = true
            await manager.prepare()
            completed = true
        }
        defer { second.cancel() }
        try await waitUntil { joined }
        #expect(!completed)
        #expect(provider.preparations == 1)
        provider.resumePreparation()
        await first.value
        await second.value
        #expect(completed)
        #expect(provider.preparations == 1)
        #expect(manager.activity == .idle)
    }

    @Test func prewarmRequestedDuringSynchronizationIsNotLost() async throws {
        let provider = ControlledProvider()
        provider.suspendPreparation = true
        let session = SBJAssistantSession<Void>()
        let factory: SBJAssistantSession<Void>.Acquire = {
            SBJAssistant(host: .init(), configuration: .init(model: .provider(provider)))
        }
        session.prewarm(factory)
        defer { provider.resumePreparation(); session.stop() }
        try await waitUntil { provider.isPreparing }
        let manager = try #require(session.viewModel)
        session.synchronize()
        session.prewarm(factory)
        provider.suspendPreparation = false
        provider.resumePreparation()
        try await waitUntil { provider.preparations == 2 && manager.activity == .idle }
        #expect(session.viewModel === manager)
        #expect(!manager.preparationFailed)
        #expect(manager.messages.isEmpty)
    }

    @Test func managerOnlyLifecyclePreparesWhenProviderBecomesReady() async throws {
        let provider = ControlledProvider()
        provider.availability = .unavailable
        let manager = SBJAssistantViewModel(assistant: SBJAssistant<Void>(host: .init(), configuration: .init(model: .provider(provider))))
        var monitoringStarted = false
        let monitoring = Task { @MainActor in
            monitoringStarted = true
            await manager.monitorAvailability()
        }
        defer { monitoring.cancel(); manager.endPresentation() }
        try await waitUntil { monitoringStarted }
        #expect(manager.availability == .unavailable)
        #expect(provider.preparations == 0)
        provider.availability = .ready
        try await waitUntil { provider.preparations == 1 && manager.activity == .idle }
        #expect(manager.availability == .ready)
        #expect(provider.sessions.isEmpty)
        #expect(manager.messages.isEmpty)
    }

	@Test func hostErrorsUseAcquiredConversationWithoutStartingInference() async throws {
		struct SaveFailure: LocalizedError {
			var errorDescription: String? { "Deferred save failed" }
		}
		let provider = ControlledProvider()
		let session = SBJAssistantSession<Void>(displayError: { "Host: " + $0 })
		#expect(!session.appendError(SaveFailure()))
		session.acquire {
			SBJAssistant(host: .init(), configuration: .init(model: .provider(provider)))
		}
		try await waitUntil { session.viewModel != nil }
		let manager = try #require(session.viewModel)
		#expect(session.appendError(CancellationError()))
		#expect(manager.messages.isEmpty)
		#expect(session.appendError(SaveFailure()))
		let failure = try #require(manager.messages.last)
		#expect(failure.role == .error)
		#expect(manager.displayText(for: failure) == "Host: Deferred save failed")
		#expect(manager.feedbackTarget == nil)
		#expect(provider.sessions.isEmpty)
		try await manager.assistant.send("Hello")
		let modelSession = try #require(provider.sessions.first)
		#expect(modelSession.inputs.allSatisfy { !String(reflecting: $0.messages).contains("Deferred save failed") })
		#expect(session.viewModel === manager)
	}
}
