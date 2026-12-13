import Foundation
import Testing
import SBJStructure
import SBJLocalization
@testable import SBJStructuredAI

@MainActor
private class ScriptedBackend: SBJAIBackend {
    var availabilityState: SBJAssistantState = .ready
    let providerName = "Scripted"
    let capabilityDiagnostics: [String] = []
    var preparations = 0
    var prompts: [String] = []
    var instructions: [String] = []
    var sessionCount = 0
    var usesMetrics = false
    var failNextResponseForContext = false
    enum Failure: Error { case context }
    func availabilityMessage(for state: SBJAssistantState) -> String? { nil }
    func prepare() async throws { preparations += 1 }
    func tokenCount(for text: String) async throws -> Int? { usesMetrics ? max(1, text.utf8.count / 16) : nil }
    func instructionTokenCount(for text: String) async throws -> Int? {
        guard usesMetrics else { return nil }
        return text.contains("─── json schema ───") ? 800 : 300
    }
    func contextCapacity() async throws -> Int? { usesMetrics ? 1000 : nil }
    func contextLimit(for error: any Error) -> SBJAIContextLimit? {
        error is Failure ? .init(tokenCount: 1100, contextSize: 1000) : nil
    }
    func makeTools(_ request: SBJAISessionToolsRequest) -> any SBJAISessionTools {
        ScriptedTools(backend: self)
    }
}

@MainActor
private final class ScriptedGuidedReasoning: SBJAIGuidedReasoning {
    enum Failure: Error { case exhausted }
    var decisions: [SBJAIReasoningDecision]
    var requests: [SBJAIInterpretationRequest] = []
    var synthesisEvidence: [String] = []
    var synthesisPaths: [[String]] = []
    var synthesisDomains: [String] = []
    var synthesisPurposes: [String] = []
    var synthesisConversations: [SBJAIGuidedConversation] = []
    var scriptedAnswers: [String] = []
    var suspendInterpretation = false
    private var waiter: CheckedContinuation<Void, Never>?
    var isSuspended: Bool { waiter != nil }

    init(decisions: [SBJAIReasoningDecision]) { self.decisions = decisions }
    func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
        requests.append(request)
        if suspendInterpretation { await withCheckedContinuation { waiter = $0 } }
        guard !decisions.isEmpty else { throw Failure.exhausted }
        return decisions.removeFirst()
    }
    func resume() {
        let pending = waiter
        waiter = nil
        pending?.resume()
    }
    func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String]) async throws -> String {
        synthesisEvidence.append(evidence)
        synthesisPaths.append(path)
        synthesisDomains.append(domain)
        synthesisPurposes.append(purpose)
        return scriptedAnswers.isEmpty ? "Answer: " + evidence : scriptedAnswers.removeFirst()
    }
    func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String], conversation: SBJAIGuidedConversation) async throws -> String {
        synthesisConversations.append(conversation)
        return try await synthesize(expression: expression, domain: domain, evidence: evidence, purpose: purpose, path: path)
    }
}

@MainActor
private final class ScriptedGuidedBackend: ScriptedBackend, SBJAIGuidedReasoningBackend {
    let reasoning: ScriptedGuidedReasoning
    var guidedCreations = 0
    init(reasoning: ScriptedGuidedReasoning) { self.reasoning = reasoning }
    func makeGuidedReasoning() -> any SBJAIGuidedReasoning {
        guidedCreations += 1
        return reasoning
    }
}

@MainActor
private struct ScriptedTools: SBJAISessionTools {
    let backend: ScriptedBackend
    let descriptors: [SBJAIToolDescriptor] = []
    func tokenCount() async throws -> Int? { backend.usesMetrics ? 150 : nil }
    func tokenCount(at index: Int) async throws -> Int? { nil }
    func makeSession(instructions: String, history: (any SBJAIHistory)?) -> any SBJAISession {
        backend.instructions.append(instructions)
        backend.sessionCount += 1
        return ScriptedSession(backend: backend, entries: (history as? ScriptedHistory)?.entries ?? [instructions])
    }
}

@MainActor
private struct ScriptedHistory: SBJAIHistory {
    let entries: [String]
    var diagnosticText: String { entries.joined(separator: "\n") }
    var entryCount: Int { entries.count }
    let toolNames: [String] = []
    let toolDefinitionDiagnostics: [String] = []
    func recoveryHistory() -> (any SBJAIHistory)? { nil }
    func turnDiagnostics(response: String) -> [String] { [] }
}

@MainActor
private final class ScriptedSession: SBJAISession {
    let backend: ScriptedBackend
    var entries: [String]
    init(backend: ScriptedBackend, entries: [String]) {
        self.backend = backend
        self.entries = entries
    }
    var history: any SBJAIHistory { ScriptedHistory(entries: entries) }
    var initialHistory: any SBJAIHistory { ScriptedHistory(entries: Array(entries.prefix(1))) }
    func prewarm() {}
    func respond(to prompt: String) async throws -> String {
        backend.prompts.append(prompt)
        entries.append(prompt)
        if backend.failNextResponseForContext {
            backend.failNextResponseForContext = false
            throw ScriptedBackend.Failure.context
        }
        let answer = "Reply: " + prompt
        entries.append(answer)
        return answer
    }
}

/// Instrument only encoding entry points; configuration remains Sendable.
private final class DiagnosticCountingEncoding: SBJStructuralEncoding, @unchecked Sendable {
    private let base = SBJJSONSchemaStructuralEncoding()
    private let lock = NSLock()
    private var counts = [0, 0]
    var calls: [Int] { lock.withLock { counts } }
    var name: String { base.name }
    var schemaInstructions: String { base.schemaInstructions }
    var keyPathInstructions: String { base.keyPathInstructions }
    var documentInstructions: String { base.documentInstructions }
    var structureHeading: String { base.structureHeading }
    func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String {
        lock.withLock { counts[0] += 1 }
        return base.encodeKeyPaths(snapshot)
    }
    func encodeDocument(_ snapshot: SBJSemanticReadSnapshot) -> String {
        lock.withLock { counts[1] += 1 }
        return base.encodeDocument(snapshot)
    }
    func encodeValue(_ value: SBJSemanticValue) -> String { base.encodeValue(value) }
}

#if DEBUG
@SBJStructure
private struct SimulatedKitchen {
    var recipe = SBJStructureSampleModel()
    static let startTimerNomenclature = SBJNomenclature(title: "Start timer")
    static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
        method.sourceName == "startTimer" ? .externalCommand : .unspecified
    }
    func startTimer(seconds: Int) -> Int {
        Issue.record("The assistant must never invoke an external structural method")
        return seconds
    }
}
#endif

// These integration tests share the main executor and exercise substantial
// synchronous structural preparation. Avoid competing five-second deadlines
// within this suite; keep every wait bounded and retain semantic assertions.
@Suite("Provider-independent assistant backend", .serialized)
@MainActor
struct SBJAIBackendTests {
    private static let waitLimit: Duration = .seconds(30)

    @Test func nativeMutationRequestsReachActorEvenWithoutEditingAuthority() async throws {
        for hasCommit in [false, true] {
            let document = SBJAssistantDocument(id: "denied", revision: 1, content: SBJStructureSampleModel(), allowsEditing: !hasCommit)
            var commits = 0
            let access: SBJAssistantDocumentAccess<SBJStructureSampleModel> = hasCommit
                ? .init(read: { document }, commit: { _, _ in commits += 1 })
                : .readOnly(read: { document })
            let coordinator = SBJAIAssistantCoordinator(context: .init(document: access,
                configuration: .init(domainInstructions: "Recipe."), backend: ScriptedBackend(),
                modelIsPrepared: false, callbacks: .init(), commands: nil))
            let snapshot = try SBJSemanticReadSnapshot(instance: document.content)
            let result = try await coordinator.requestLeafMutation(document: document, context: snapshot, path: ["Servings"], value: "7")
            #expect(result == SBJAINativeToolGuidance.mutationDenied)
            #expect(coordinator.pendingProposal == nil)
            #expect(!coordinator.canApprove)
            #expect(commits == 0)
            #expect(document.content.servings == 4)
        }
    }

    @Test func diagnosticEncodingsAreCachedForOnePreparedSnapshot() throws {
        let encoding = DiagnosticCountingEncoding()
        let backend = ScriptedGuidedBackend(reasoning: .init(decisions: []))
        var document = SBJAssistantDocument(id: "diagnostics", revision: 0, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Test domain.",
                structure: .init(traversalOptions: .all, encoding: encoding),
                reasoning: .init(strategy: .guided, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: true,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        try #require(coordinator.structureContext != nil)
        #expect(encoding.calls == [0, 0])
        let initial = coordinator.frameworkDiagnostics
        #expect(encoding.calls == [1, 1])
        for _ in 0..<20 {
            #expect(coordinator.frameworkDiagnostics == initial)
            _ = coordinator.exportText()
        }
        #expect(encoding.calls == [1, 1])
        document = .init(id: document.id, revision: 1, content: document.content, isolation: .valueSemantic, allowsEditing: false)
        coordinator.prewarm()
        try #require(coordinator.structureContext != nil)
        #expect(encoding.calls == [1, 1])
        _ = coordinator.frameworkDiagnostics
        #expect(encoding.calls == [2, 2])
        coordinator.deactivate()
        _ = coordinator.frameworkDiagnostics
        #expect(encoding.calls == [2, 2])
    }

    @Test func publicFactoryCapturesConfigurationAndForwardsCallbacks() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .readValue, path: ["Name"], selectors: [], value: "", detail: "Read name")
        ])
        let backend = ScriptedGuidedBackend(reasoning: reasoning)
        let document = SBJAssistantDocument(id: "configuration", revision: 7, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        var reads = 0
        var events: [SBJAssistantDiagnostic] = []
        let configuration = SBJAIConfiguration(
            languageModel: .backend(backend),
            domainInstructions: "Host-owned recipe policy.", documentName: "recipe",
            structure: .init(traversalOptions: .all, encoding: SBJExpandedKeyPathEncoding()),
            reasoning: .init(strategy: .guided, semanticMatching: SBJAINoSemanticMatching())
        )
        let result = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: {
            reads += 1
            return document
        }), configuration: configuration, callbacks: .init(
            diagnostic: { event, _, _ in events.append(event) }, displayError: { "Host: " + $0 }
        ))
        #expect(reads == 0)
        let assistant = try #require(result)
        #expect(assistant.displayError("error") == "Host: error")
        #expect(backend.guidedCreations == 1)
        assistant.activate()
        defer { reasoning.resume(); assistant.deactivate() }
        reasoning.suspendInterpretation = true
        assistant.submit("What is the recipe name?")
        let deadline = ContinuousClock.now.advanced(by: Self.waitLimit)
        while !reasoning.isSuspended && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        try #require(reasoning.isSuspended)
        #expect(reasoning.requests.last?.domain == "Host-owned recipe policy.")
        #expect(backend.sessionCount == 0)
        #expect(assistant.frameworkDiagnostics.contains { $0 == "Structural encoding: " + SBJExpandedKeyPathEncoding().name })
        assistant.stop()
        #expect(events.last?.code == "request.stopped")
    }

    @Test func evaluationRunnerUsesActualCoordinator() async throws {
        let backend = ScriptedBackend()
        let document = SBJAssistantDocument(id: "evaluation", revision: 0, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Test domain.", documentName: "document",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .autonomousTools, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        let item = SBJAIEvaluationCase(id: "scripted", prompt: "Hello", expectedTool: "readValue", expectedPath: [], expectedAnswer: "Reply: Hello", expectsProposal: false)
        let result = try await SBJAIEvaluation.run(item, assistant: coordinator, timeout: Self.waitLimit)
        #expect(result.status == "completed")
        #expect(result.answerMatched == true)
        #expect(result.toolMatched == false)
        #expect(result.proposalMatched)
        #expect(SBJAIEvaluationAssessment(result: result) == .checksFailed)
        let comparison = SBJAIEvaluationComparison(baseline: "a", candidate: "b", runs: [
            .init(repetition: 1, strategy: "a", context: "automatic", results: [result]),
            .init(repetition: 1, strategy: "b", context: "automatic", results: [result]),
            .init(repetition: 1, strategy: "b", context: "outline", results: [result])
        ], retrievalRuns: [])
        #expect(comparison.inference.count == 1)
        #expect(comparison.unmatchedInferenceCases == 1)
        #expect(comparison.inference.first?.secondsDelta == 0)
        #expect(comparison.inference.first?.baseline == .checksFailed)
        #expect(!coordinator.isActive)
        let summary = SBJAIEvaluationSummary(results: [result])
        #expect(summary.completed == 1)
        #expect(summary.toolChecks == 1)
        #expect(summary.toolMatches == 0)
        #expect(summary.answerMatches == 1)
        let turns = try await SBJAIEvaluation.conversation([item, item], assistant: coordinator, timeoutPerTurn: Self.waitLimit, contextMode: .outline(rootLimit: 0))
        #expect(turns.count == 2)
        #expect(backend.instructions.last?.contains("partial structural outline") == true)
        #expect(backend.instructions.last?.hasPrefix("Test domain.") == true)
        #expect(backend.sessionCount == 2)
    }

    @Test func conversationPreservesDomainAndReusesSession() async throws {
        let backend = ScriptedBackend()
        let document = SBJAssistantDocument(id: "test", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Test domain.", documentName: "document",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .autonomousTools, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        #expect(coordinator.availabilityProviderName == "Scripted")
        coordinator.submit("First")
        try await complete(coordinator)
        coordinator.submit("Second")
        try await complete(coordinator)
        #expect(backend.preparations == 1)
        #expect(backend.sessionCount == 1)
        #expect(backend.instructions.first?.contains("Test domain.") == true)
        #expect(backend.prompts == ["First", "Second"])
        #expect(coordinator.messages.map(\.text) == ["First", "Reply: First", "Second", "Reply: Second"])
        #expect(coordinator.frameworkTranscript?.contains("Reply: First") == true)
        let audit = coordinator.communicationAudit
        #expect(audit.map(\.expression) == ["First", "Second"])
        #expect(audit.allSatisfy { $0.status == "finished" })
        #expect(audit.first?.events.contains { $0.contains("Submitted prompt:\nFirst") } == true)
        #expect(audit.first?.events.contains { $0.contains("Reply: First") } == true)
        #expect(audit.last?.events.contains { $0.contains("Submitted prompt:\nSecond") } == true)
        #expect(coordinator.exportText().contains("Communication audit"))
        coordinator.startNewSession()
        #expect(coordinator.messages.isEmpty)
        #expect(coordinator.communicationAudit.isEmpty)
    }

    @Test func adaptiveContextRetainsDomainAndAddsBoundedHints() async throws {
        let backend = ScriptedBackend()
        backend.usesMetrics = true
        let document = SBJAssistantDocument(id: "adaptive", revision: 1, content: SBJSemanticReadFixture(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Complete domain rules.", documentName: "record",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .autonomousTools, semanticMatching: SBJTestSemanticMatching(paths: [["Experience level"]]))),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        let question = "What is the record level?"
        coordinator.submit(question)
        try await complete(coordinator)
        let text = try #require(backend.instructions.first)
        #expect(text.hasPrefix("Complete domain rules."))
        #expect(text.contains("partial structural outline"))
        #expect(!text.contains("─── json schema ───"))
        #expect(text.contains("discoverStructure"))
        #expect(coordinator.messages.first?.text == question)
        let prompt = try #require(backend.prompts.first)
        #expect(prompt.hasPrefix(question))
        #expect(prompt.contains("Application retrieval hints"))
        #expect(prompt.contains("Experience level"))
        #expect(coordinator.frameworkDiagnostics.contains { $0.contains("Structure delivery: adaptive outline") })
        coordinator.printInstructions()
        #expect(coordinator.messages.last?.text == text)
    }

    @Test func firstTurnContextFailureRetriesWithRootDiscovery() async throws {
        let backend = ScriptedBackend()
        backend.failNextResponseForContext = true
        let document = SBJAssistantDocument(id: "recovery", revision: 1, content: 42, isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Domain retained.", documentName: "document",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .autonomousTools, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("First")
        try await complete(coordinator)
        #expect(backend.sessionCount == 2)
        #expect(backend.prompts == ["First", "First"])
        #expect(backend.instructions.last?.hasPrefix("Domain retained.") == true)
        #expect(backend.instructions.last?.contains("Root declaration outline (0 of 0") == true)
        #expect(coordinator.messages.last?.text == "Reply: First")
    }

    #if DEBUG
    @Test func guidedBackendUsesSharedCoordinatorWithoutNativeSession() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .readValue, path: ["Vegetarian"], selectors: [], value: "false", detail: "Check meat-free")
        ])
        let backend = ScriptedGuidedBackend(reasoning: reasoning)
        let document = SBJAssistantDocument(id: "guided", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Recipe domain.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .guided, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        #expect(coordinator.configureEvaluationContext(.automatic))
        #expect(!coordinator.configureEvaluationContext(.outline(rootLimit: 0)))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("Is the dish meat-free?")
        try await complete(coordinator)
        #expect(backend.guidedCreations == 1)
        #expect(backend.preparations == 1)
        #expect(backend.sessionCount == 0)
        #expect(backend.prompts.isEmpty)
        #expect(reasoning.requests.first?.expression == "Is the dish meat-free?")
        #expect(reasoning.requests.first?.domain == "Recipe domain.")
        #expect(reasoning.synthesisEvidence == ["value: true"])
        #expect(reasoning.synthesisPaths == [["Vegetarian"]])
        #expect(reasoning.synthesisDomains == ["Recipe domain."])
        #expect(coordinator.messages.last?.text == "Answer: value: true")
        #expect(coordinator.messages.last?.evidence == "Vegetarian: value: true")
        #expect(coordinator.messages.last?.keyPath == ["Vegetarian"])
        #expect(coordinator.messages.last?.executionResult == "Read result (no changes applied): value: true")
        #expect(coordinator.exportText().contains("Read result (no changes applied): value: true"))
        #expect(coordinator.frameworkDiagnostics.contains { $0.hasPrefix("StructuredAI build:") })
        #expect(coordinator.exportText().contains("Document evidence: Vegetarian: value: true"))
        #expect(reasoning.synthesisPurposes == [""])
        #expect(coordinator.frameworkTranscript == nil)
        #expect(coordinator.evaluationToolCalls.isEmpty)
        #expect(coordinator.frameworkDiagnostics.contains { $0.contains("Guided outcome: read") })
        let trace = coordinator.frameworkDiagnostics.joined(separator: "\n")
        #expect(trace.contains("Ranked retrieval candidates in order"))
        #expect(trace.contains("Host projection paths in ID order"))
        #expect(trace.contains("Mapped decision before host validation"))
        #expect(trace.contains("Check meat-free"))
        #expect(trace.contains("Host decision validation passed"))
        // A custom backend is not claimed to have submitted an Apple prompt.
        #expect(!trace.contains("guided.interpretation actual prompt:"))
    }

    @Test func guidedPathIndependentResponseDoesNotClaimDocumentEvidence() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .respond, path: [], selectors: [], value: "", detail: "Hello!")
        ])
        let backend = ScriptedGuidedBackend(reasoning: reasoning)
        let document = SBJAssistantDocument(id: "conversation", revision: 0, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Respond naturally to general conversation.",
                reasoning: .init(strategy: .guided, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false, callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("Hello")
        try await complete(coordinator)
        #expect(coordinator.messages.last?.text == "Hello!")
        #expect(coordinator.guidedConversation.turns.last?.status == .response)
        #expect(coordinator.guidedConversation.turns.last?.evidence.isEmpty == true)
        #expect(coordinator.guidedConversation.turns.last?.answer == "Hello!")
        #expect(reasoning.synthesisEvidence.isEmpty)
        #expect(coordinator.evaluationToolCalls.isEmpty)
        #expect(backend.sessionCount == 0)
        #expect(coordinator.frameworkDiagnostics.contains { $0.contains("Path-independent response; no document values read") })
    }

    @Test func guidedSelectionDoesNotSilentlyFallBackToTools() async throws {
        let backend = ScriptedBackend()
        let document = SBJAssistantDocument(id: "unsupported", revision: 0, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .guided, semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        #expect(coordinator.availabilityState == .unsupported)
        #expect(!coordinator.canSubmit)
        coordinator.submit("Read recipe name")
        #expect(backend.sessionCount == 0)
        #expect(coordinator.messages.isEmpty)
    }

    @Test func guidedProposalSurvivesTurnAndRequiresExplicitApproval() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "6", detail: "Set servings"),
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "Set servings")
        ])
        let backend = ScriptedBackend()
        var document = SBJAssistantDocument(id: "guided-write", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        var saves = 0
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .init(read: { document }, commit: { candidate, expected in
                saves += 1
                document = .init(id: expected.id, revision: expected.revision + 1, content: candidate, isolation: .valueSemantic, allowsEditing: true)

            }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("Set servings to 6")
        try await complete(coordinator)
        #expect(coordinator.pendingProposal?.changes.contains { $0.field == "Servings" && $0.proposedValue == "6" } == true)
        #expect(coordinator.canApprove)
        #expect(!coordinator.canSubmit)
        #expect(saves == 0)
        #expect(document.content.servings == 4)
        coordinator.reject()
        #expect(coordinator.pendingProposal == nil)
        #expect(coordinator.canSubmit)
        #expect(saves == 0)
        coordinator.submit("Set servings to 8")
        try await complete(coordinator)
        #expect(coordinator.pendingProposal?.changes.contains { $0.field == "Servings" && $0.proposedValue == "8" } == true)
        coordinator.approve()
        #expect(saves == 1)
        #expect(document.content.servings == 8)
        #expect(document.revision == 2)
        #expect(coordinator.pendingProposal == nil)
        #expect(coordinator.structureContext == nil)
        #expect(coordinator.messages.last?.text == "Changes applied.")
        let audit = coordinator.communicationAudit
        #expect(audit.map(\.status) == ["rejected", "applied"])
        #expect(audit.map(\.expression) == ["Set servings to 6", "Set servings to 8"])
        #expect(audit.last?.documentRevision == 1)
        #expect(audit.last?.events.contains { $0.contains("Current: 4") && $0.contains("Proposed: 8") } == true)
        #expect(audit.last?.events.contains { $0.contains("Human approved proposal") } == true)
        #expect(audit.last?.events.contains { $0.contains("Actor committed confirmed content; resulting revision: 2") } == true)
        #expect(audit.last?.diagnostics.contains { $0.contains("Mapped decision before host validation") } == true)
        #expect(coordinator.exportText().contains("Set servings to 6"))
        #expect(coordinator.exportText().contains("Actor committed confirmed content"))
        #expect(coordinator.guidedConversation.turns.map(\.status) == [.rejected, .applied])
        #expect(coordinator.guidedConversation.turns.last?.dispositionRevision == 2)
        #expect(reasoning.requests.last?.conversation.turns.last?.status == .rejected)
        #expect(reasoning.synthesisEvidence.isEmpty)
        #expect(backend.sessionCount == 0)
    }

    @Test func guidedCommandUsesSeparateReviewAndHostDispatch() async throws {
        var document = SBJAssistantDocument(id: "kitchen", revision: 1, content: SimulatedKitchen(), isolation: .valueSemantic, allowsEditing: false)
        let snapshot = try SBJSemanticReadSnapshot(instance: document.content)
        let path = try #require(snapshot.guidedSemanticIndex.entries.first {
            snapshot.guidedSemanticIndex.method(for: $0.path)?.definition.sourceName == "startTimer"
        }).path
        let invalid = SBJAIReasoningDecision(action: .proposeCommand, path: path, selectors: [], value: "[\"30\"]", detail: "Start timer")
        let valid = SBJAIReasoningDecision(action: .proposeCommand, path: path, selectors: [], value: "[30]", detail: "Start timer")
        let reasoning = ScriptedGuidedReasoning(decisions: [invalid, valid, valid])
        var dispatches: [SBJAICommandRequest] = []
        var acknowledgment: SBJAICommandHandler.Completion?
        let commands = SBJAICommandExecution(handler: .init(resolve: { selection in
            #expect(selection.declarationPath == path)
            #expect(selection.resolvedPath == path)
            #expect(selection.documentID == "kitchen")
            return .init(name: "Start timer", target: "timer-01")
        }, validate: { request in
            #expect(request.selection.arguments == Data("[30]".utf8))
        }, authorize: { _ in true }, dispatch: { request, completion in
            dispatches.append(request)
            acknowledgment = completion
        }), timeout: .seconds(30))
        let coordinator = SBJAIAssistantCoordinator(context: .init(document: .readOnly(read: { document }),
            configuration: .init(domainInstructions: "Kitchen.", reasoning: .init(strategy: .customGuided(reasoning),
                semanticMatching: SBJTestSemanticMatching(paths: [path]), methodAuthorization: { method, intent in
                    method.definition.sourceName == "startTimer" && intent == .command
                })), backend: ScriptedBackend(), modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: commands))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("Start timer with invalid argument")
        try await complete(coordinator)
        #expect(commands.pendingReview == nil)
        #expect(dispatches.isEmpty)
        coordinator.submit("Start timer for 30 seconds")
        try await complete(coordinator)
        let review = try #require(commands.pendingReview)
        #expect(review.selection.revision == 1)
        #expect(coordinator.pendingProposal == nil)
        #expect(!coordinator.canSubmit)
        #expect(!coordinator.canApprove)
        #expect(dispatches.isEmpty)
        coordinator.approve()
        #expect(dispatches.isEmpty)
        try commands.approve(id: review.id)
        #expect(dispatches == [review])
        #expect(commands.state == .awaitingAcknowledgment(review))
        #expect(coordinator.communicationAudit.last?.status == "command awaiting acknowledgment")
        #expect(coordinator.communicationAudit.last?.events.contains { $0.contains("timer-01") } == true)
        coordinator.startNewSession()
        #expect(coordinator.communicationAudit.isEmpty)
        #expect(commands.state == .awaitingAcknowledgment(review))
        let completion = try #require(acknowledgment)
        completion(.executed("Timer started"))
        #expect(commands.state == .completed(review, .executed("Timer started")))
        #expect(coordinator.communicationAudit.isEmpty) // No late acknowledgment in a reset conversation.
        #expect(reasoning.synthesisEvidence.isEmpty)
        coordinator.submit("Start timer again")
        try await complete(coordinator)
        let stale = try #require(commands.pendingReview)
        document = .init(id: document.id, revision: 2, content: document.content, isolation: .valueSemantic, allowsEditing: false)
        #expect(throws: SBJAICommandExecution.Failure.stale) { try commands.approve(id: stale.id) }
        #expect(dispatches.count == 1)
        #expect(document.content.recipe.servings == 4)
    }

    @Test func guidedMethodsUseDomainImplementationAndSharedApproval() async throws {
        var document = SBJAssistantDocument(id: "guided-methods", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        let snapshot = try SBJSemanticReadSnapshot(instance: document.content)
        let methodPath = try #require(snapshot.guidedSemanticIndex.entries.first {
            snapshot.guidedSemanticIndex.method(for: $0.path)?.definition.sourceName == "scaleRecipe"
        }).path
        let calculationPath = try #require(snapshot.guidedSemanticIndex.entries.first {
            snapshot.guidedSemanticIndex.method(for: $0.path)?.definition.sourceName == "projectedPreparationMinutes"
        }).path
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .invokeMethod, path: calculationPath, selectors: [], value: "[3,false]", detail: ""),
            .init(action: .previewMethod, path: methodPath, selectors: [], value: "[8]", detail: ""),
            .init(action: .proposeMethod, path: methodPath, selectors: [], value: "[8]", detail: "")
        ])
        var saves = 0
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .init(read: { document }, commit: { candidate, expected in
                saves += 1
                document = .init(id: expected.id, revision: expected.revision + 1, content: candidate, isolation: .valueSemantic, allowsEditing: true)

            }), configuration: .init(domainInstructions: "Recipe.", reasoning: .init(
                strategy: .customGuided(reasoning), semanticMatching: SBJTestSemanticMatching(paths: [calculationPath, methodPath]),
                methodAuthorization: { method, intent in
                    guard method.ownerPath.isEmpty else { return false }
                    switch (method.definition.sourceName, intent) {
                    case ("projectedPreparationMinutes", .calculate), ("scaleRecipe", .preview), ("scaleRecipe", .propose): return true
                    default: return false
                    }
                })), backend: ScriptedBackend(), modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("Preparation time for 3 sequential batches?")
        try await complete(coordinator)
        #expect(coordinator.messages.last?.text == "method result: 60")
        #expect(coordinator.pendingProposal == nil)
        coordinator.submit("What if I scale the recipe to 8 servings?")
        try await complete(coordinator)
        #expect(coordinator.messages.last?.text.contains("Projected changes (not applied)") == true)
        #expect(coordinator.pendingProposal == nil)
        #expect(document.content.servings == 4)
        coordinator.submit("Scale the recipe to 8 servings")
        try await complete(coordinator)
        #expect(coordinator.canApprove)
        #expect(coordinator.pendingProposal?.changes.contains { $0.oldValue == "4" && $0.proposedValue == "8" } == true)
        #expect(saves == 0)
        #expect(document.content.servings == 4)
        coordinator.approve()
        #expect(saves == 1)
        #expect(document.content.servings == 8)
        #expect(document.content.ingredients[0].quantity == 4)
        #expect(coordinator.pendingProposal == nil)
        #expect(reasoning.synthesisEvidence.isEmpty)
        #expect(coordinator.guidedConversation.turns.last?.status == .applied)
    }

    @Test func guidedFollowUpsUseBoundedHistoryAndCurrentEvidence() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read servings"),
            .init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Double servings hypothetically"),
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "Apply requested doubling"),
            .init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read updated servings"),
            .init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read new document")
        ])
        reasoning.scriptedAnswers = ["4 servings", "8 servings"]
        let backend = ScriptedBackend()
        var document = SBJAssistantDocument(id: "recipe-one", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        var saves = 0
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .init(read: { document }, commit: { candidate, expected in
                saves += 1
                document = .init(id: expected.id, revision: expected.revision + 1, content: candidate, isolation: .valueSemantic, allowsEditing: true)

            }), configuration: .init(domainInstructions: "Doubling the recipe doubles servings.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("How many portions?")
        try await complete(coordinator)
        #expect(reasoning.requests.first?.conversation.turns.isEmpty == true)
        coordinator.submit("What if I doubled it?")
        try await complete(coordinator)
        let second = try #require(reasoning.requests.last)
        #expect(second.expression == "What if I doubled it?")
        #expect(second.domain == "Doubling the recipe doubles servings.")
        #expect(second.conversation.turns.last?.resolvedPath == ["Servings"])
        #expect(second.conversation.turns.last?.evidence == "value: 4")
        #expect(reasoning.synthesisConversations.last == second.conversation.synthesisContext)
        #expect(reasoning.synthesisConversations.last?.turns.last?.evidence.isEmpty == true)
        #expect(reasoning.synthesisConversations.last?.turns.last?.answer.isEmpty == true)
        #expect(reasoning.synthesisEvidence == ["value: 4", "value: 4"])
        coordinator.submit("Make that change.")
        try await complete(coordinator)
        let third = try #require(reasoning.requests.last)
        #expect(third.conversation.turns.last?.purpose == "Double servings hypothetically")
        #expect(third.conversation.turns.last?.answer.contains("8 servings") == true)
        #expect(coordinator.pendingProposal?.changes.contains { $0.field == "Servings" && $0.proposedValue == "8" } == true)
        #expect(document.content.servings == 4)
        #expect(saves == 0)
        coordinator.approve()
        #expect(saves == 1)
        coordinator.submit("How many now?")
        try await complete(coordinator)
        #expect(reasoning.requests.last?.conversation.turns.last?.status == .applied)
        #expect(reasoning.requests.last?.conversation.turns.last?.dispositionRevision == 2)
        #expect(reasoning.synthesisEvidence.last == "value: 8")
        document = .init(id: "recipe-two", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        coordinator.submit("How many servings?")
        try await complete(coordinator)
        #expect(reasoning.requests.last?.conversation.turns.isEmpty == true)
        #expect(reasoning.synthesisEvidence.last == "value: 4")
        #expect(coordinator.guidedConversation.turns.count == 1)
        coordinator.startNewSession()
        #expect(coordinator.guidedConversation.turns.isEmpty)
        #expect(coordinator.messages.isEmpty)
        #expect(backend.sessionCount == 0)
    }

    @Test func guidedHostRevisionDiscardsProposalButRetainsReference() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "6", detail: "Set servings"),
            .init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read current servings")
        ])
        let backend = ScriptedBackend()
        var document = SBJAssistantDocument(id: "same-recipe", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .init(read: { document }, commit: { _, _ in
                Issue.record("Unexpected persistence")
                throw CancellationError()
            }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("Set servings to 6")
        try await complete(coordinator)
        #expect(coordinator.guidedConversation.turns.last?.status == .proposed)
        #expect(coordinator.pendingProposal != nil)
        document = .init(id: "same-recipe", revision: 2, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        coordinator.synchronize()
        #expect(coordinator.pendingProposal == nil)
        #expect(coordinator.guidedConversation.turns.last?.status == .discarded)
        coordinator.submit("How many are there now?")
        try await complete(coordinator)
        #expect(reasoning.requests.last?.conversation.turns.last?.status == .discarded)
        #expect(reasoning.synthesisEvidence.last == "value: 4")
        #expect(coordinator.guidedConversation.turns.last?.revision == 2)
        #expect(coordinator.guidedConversation.turns.last?.status == .read)
    }

    @Test func guidedClarificationRetainsMemberReference() async throws {
        let path = ["Pantry By ID", "*", "Quantity"]
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .readValue, path: path, selectors: [.init(position: 2, expression: "olive oil")], value: "", detail: "Read quantity"),
            .init(action: .readValue, path: path, selectors: [.init(position: 2, expression: "stock-002")], value: "", detail: "Read clarified member")
        ])
        let backend = ScriptedBackend()
        let document = SBJAssistantDocument(id: "clarify", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJTestSemanticMatching(paths: [path]))),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { coordinator.deactivate() }
        coordinator.submit("What is the quantity of olive oil in pantry by ID?")
        try await complete(coordinator)
        let clarification = try #require(coordinator.guidedConversation.turns.last)
        #expect(clarification.status == .clarification)
        #expect(clarification.declarationPath == path)
        #expect(clarification.resolvedPath.isEmpty)
        #expect(clarification.evidence.contains("stock-001"))
        #expect(clarification.evidence.contains("stock-002"))
        coordinator.submit("stock-002")
        try await complete(coordinator)
        let followup = try #require(reasoning.requests.last)
        #expect(followup.conversation.turns.last == clarification)
        #expect(followup.declarations.contains { $0.path == path })
        #expect(reasoning.synthesisEvidence.last == "value: 2")
        #expect(coordinator.guidedConversation.turns.last?.resolvedPath == ["Pantry By ID", "stock-002", "Quantity"])
    }

    @Test func matrixKeepsGroundedEvidenceSeparateFromSynthesis() async throws {
        let item = SBJAIEvaluationCase(id: "read", prompt: "How many portions?", expectedTool: "readValue", expectedPath: ["Servings"], expectedAnswer: "4", expectsProposal: false)
        let expectation = SBJAIEvaluationEvidenceExpectation(action: .readValue, guidedStatus: "read", guidedPath: ["Servings"],
            nativeTools: ["readValue"], nativePath: ["Servings"], exactEvidence: "value: 4", evidenceFragments: [], answerAlternatives: [["4"]])
        let scenario = SBJAIEvaluationScenario(id: "read", turns: [item], expectations: [item.id: expectation])
        var creations = 0
        var checkpoints = 0
        let config = SBJAIEvaluationConfiguration(model: "scripted", reasoning: "guided", matching: "none") { _ in
            creations += 1
            let reasoning = ScriptedGuidedReasoning(decisions: [.init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read portions")])
            reasoning.scriptedAnswers = ["Evidence is insufficient."]
            let document = SBJAssistantDocument(id: "matrix", revision: 0, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
            return SBJAIAssistantCoordinator(context: .init(document: .readOnly(read: { document }),
                configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: ScriptedBackend(), modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil))
        }
        let report = try await SBJAIEvaluation.matrix(configurations: [config], scenarios: [scenario], repetitions: 2,
            timeoutPerTurn: Self.waitLimit, progress: { _ in }, checkpoint: { _ in checkpoints += 1 })
        #expect(creations == 2)
        #expect(checkpoints == 3)
        #expect(report.runs.count == 2)
        #expect(report.summaries.first?.plannedTurns == 2)
        #expect(report.summaries.first?.executionMatches == 2)
        #expect(report.summaries.first?.answerMatches == 0)
        let result = try #require(report.runs.first?.results.first)
        #expect(result.response == "Evidence is insufficient.")
        #expect(result.metrics?.guided?.evidence == "value: 4")
        #expect(result.metrics?.guided?.resolvedPath == ["Servings"])
        #expect(result.answerMatched == false)
        #expect(result.metrics?.guided?.answer == "Evidence is insufficient.")
        let check = try #require(report.runs.first?.checks.first)
        #expect(check.executionMatched)
        #expect(check.answerMatched == false)
        #expect(check.assessment == .checksFailed)
    }

    @Test func matrixRecordsUnsupportedConfigurationWithoutInventingResults() async throws {
        let item = SBJAIEvaluationCase(id: "a", prompt: "Question", expectedTool: nil, expectedPath: nil, expectedAnswer: nil, expectsProposal: false)
        let config = SBJAIEvaluationConfiguration(model: "unavailable", reasoning: "guided", matching: "none") { _ in nil }
        let report = try await SBJAIEvaluation.matrix(configurations: [config], scenarios: [.init(id: "a", turns: [item]), .init(id: "b", turns: [item])], repetitions: 1,
            timeoutPerTurn: Self.waitLimit, progress: { _ in }, checkpoint: { _ in })
        #expect(report.runs.count == 1)
        #expect(report.runs.first?.error != nil)
        #expect(report.summaries.first?.plannedTurns == 2)
        #expect(report.summaries.first?.observedTurns == 0)
    }

    @Test func guidedEvaluationCapturesProposalAfterTurnCompletion() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "6", detail: "Set servings")
        ])
        let backend = ScriptedBackend()
        let document = SBJAssistantDocument(id: "guided-evaluation", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .init(read: { document }, commit: { _, _ in
                Issue.record("Evaluation must not persist")
                throw CancellationError()
            }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        let item = SBJAIEvaluationCase(id: "guided", prompt: "Set servings to 6", expectedTool: nil, expectedPath: nil, expectedAnswer: nil, expectsProposal: true,
            expectedProposedChanges: [.init(field: "Servings", oldValue: "4", proposedValue: "6"),
                .init(field: "Total recipe calories", oldValue: "1680", proposedValue: "2520")])
        let result = try await SBJAIEvaluation.run(item, assistant: coordinator, timeout: Self.waitLimit)
        #expect(result.status == "completed")
        #expect(result.proposalMatched)
        #expect(result.toolCalls?.isEmpty == true)
        #expect(!coordinator.isActive)
    }

    @Test func guidedStaleDocumentCannotStageMutation() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "6", detail: "Set servings")
        ])
        reasoning.suspendInterpretation = true
        let backend = ScriptedBackend()
        var document = SBJAssistantDocument(id: "guided-stale", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .init(read: { document }, commit: { _, _ in
                Issue.record("Stale request must not persist")
                throw CancellationError()
            }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { reasoning.resume(); coordinator.deactivate() }
        coordinator.submit("Set servings to 6")
        let deadline = ContinuousClock.now.advanced(by: Self.waitLimit)
        while !reasoning.isSuspended && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        try #require(reasoning.isSuspended)
        document = .init(id: document.id, revision: 2, content: document.content, isolation: .valueSemantic, allowsEditing: true)
        reasoning.resume()
        try await complete(coordinator)
        #expect(coordinator.pendingProposal == nil)
        #expect(coordinator.messages.last?.speaker == .error)
        #expect(coordinator.structureContext == nil)
        #expect(reasoning.synthesisEvidence.isEmpty)
    }

    @Test func guidedStopIgnoresLateInterpretation() async throws {
        let reasoning = ScriptedGuidedReasoning(decisions: [
            .init(action: .readValue, path: ["Name"], selectors: [], value: "", detail: "Name")
        ])
        reasoning.suspendInterpretation = true
        let backend = ScriptedBackend()
        let document = SBJAssistantDocument(id: "guided-stop", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let coordinator = SBJAIAssistantCoordinator(context: .init(
            document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Recipe.", documentName: "recipe",
                structure: .init(traversalOptions: .all, encoding: SBJJSONSchemaStructuralEncoding()),
                reasoning: .init(strategy: .customGuided(reasoning), semanticMatching: SBJAINoSemanticMatching())),
            backend: backend, modelIsPrepared: false,
            callbacks: .init(diagnostic: nil, displayError: { $0 }), commands: nil
        ))
        coordinator.activate()
        defer { reasoning.resume(); coordinator.deactivate() }
        coordinator.submit("Read the recipe name")
        let deadline = ContinuousClock.now.advanced(by: Self.waitLimit)
        while !reasoning.isSuspended && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        try #require(reasoning.isSuspended)
        coordinator.stop()
        let stoppedDiagnostics = coordinator.frameworkDiagnostics
        let stoppedAudit = coordinator.communicationAudit
        #expect(stoppedAudit.last?.status == "stopped")
        #expect(stoppedAudit.last?.diagnostics.contains { $0.contains("Host projection paths in ID order") } == true)
        #expect(stoppedDiagnostics.contains { $0.contains("Guided trace captured at stop") })
        #expect(stoppedDiagnostics.contains { $0.contains("Host projection paths in ID order") })
        reasoning.resume()
        // Let the deliberately non-cooperative scripted inference unwind.
        let unwindDeadline = ContinuousClock.now.advanced(by: Self.waitLimit)
        while !reasoning.decisions.isEmpty && ContinuousClock.now < unwindDeadline { try await Task.sleep(for: .milliseconds(10)) }
        try #require(reasoning.decisions.isEmpty)
        #expect(!coordinator.isResponding)
        #expect(coordinator.messages.last?.text == "Request stopped.")
        #expect(coordinator.frameworkDiagnostics == stoppedDiagnostics)
        #expect(coordinator.communicationAudit == stoppedAudit)
        #expect(coordinator.guidedConversation.turns.isEmpty)
        #expect(reasoning.synthesisEvidence.isEmpty)
        #expect(coordinator.pendingProposal == nil)
    }

    #endif

    private func complete<Root>(_ coordinator: SBJAIAssistantCoordinator<Root>) async throws {
        let deadline = ContinuousClock.now.advanced(by: Self.waitLimit)
        while coordinator.isResponding && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(!coordinator.isResponding)
    }
}
