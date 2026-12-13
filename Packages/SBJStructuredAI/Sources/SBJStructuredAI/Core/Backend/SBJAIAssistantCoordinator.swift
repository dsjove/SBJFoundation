import Foundation
import Observation
import SBJStructure

/// Conversational boundary. Mutation transactions are independent of native tools.
/// Architecture: Bridge boundary: coordinate communication, lifecycle, context,
/// explicit decisions and outcomes. Transport linguistic content to AI unchanged;
/// do not infer semantic relevance or intent.
@MainActor
@Observable
final class SBJAIAssistantCoordinator<Root>: SBJAssistant, SBJAIEvaluationObserving, SBJAIEvaluationConfiguring {
    var availabilityState: SBJAssistantState {
        context.configuration.reasoning.strategy.usesGuidedReasoning && guidedReasoning == nil ? .unsupported : backend.availabilityState
    }
    var availabilityProviderName: String? { backend.providerName }
    func availabilityMessage(for state: SBJAssistantState) -> String? { backend.availabilityMessage(for: state) }
    var commands: SBJAICommandExecution? { context.commands }
    let feedback = SBJAssistantFeedback()
    private(set) var messages: [SBJAssistantMessage] = []
    var pendingProposal: SBJStructuralChangeSummary? { transaction.summary }
    var isCommitting: Bool { transaction.isCommitting }
    private let transaction: SBJAssistantTransaction<Root>
    private let requestState = SBJAIRequestLifecycle()
    var isResponding: Bool { requestState.isResponding }
    var currentTurnID: UUID { requestState.turnID }
    private(set) var isActive = false
    private let sessionState = SBJAISessionState()
    /// Available for inspection without parsing the native session transcript.
    var structureContext: SBJSemanticReadSnapshot? { sessionState.structureContext }
    var sessionInstructions: String? { sessionState.sessionInstructions }
    private let diagnosticsState = SBJAICoordinatorDiagnostics()
    var frameworkDiagnostics: [String] {
        diagnosticsState.lines(snapshot: sessionState.structureContext, encoding: structuralEncoding,
                               matchingName: context.configuration.reasoning.semanticMatching.name)
    }
    var frameworkTranscript: String? { diagnosticsState.frameworkTranscript }
    private let audit = SBJAssistantAuditJournal()
    var communicationAudit: [SBJAssistantAuditTurn] {
        guard audit.documentID == snapshot()?.id else { return [] }
        return audit.turns
    }

    private func auditEvent(_ text: String, status: String? = nil) {
        audit.event(requestState.turnID, text, status: status)
    }

    private func captureAudit(status: String, additional: [String] = [], transcript: String? = nil) {
        audit.capture(requestState.turnID, diagnostics: frameworkDiagnostics + additional,
                      transcript: transcript ?? frameworkTranscript, status: status)
    }
    var evaluationToolCalls: [SBJAIEvaluationToolCall] { diagnosticsState.evaluationToolCalls }
    var evaluationMetrics: SBJAIEvaluationTurnMetrics { diagnosticsState.evaluationMetrics }
    var canSubmit: Bool { isActive && !requestState.isResponding && !isCommitting && pendingProposal == nil && commands?.pendingReview == nil && hasDocument && availabilityState == .ready }
    var canApprove: Bool { isActive && transaction.canApprove }
    var hasDocument: Bool { snapshot() != nil }
    var feedbackRevision: Int { snapshot()?.revision ?? -1 }

    private let context: SBJAIContext<Root>
    private let guidedReasoning: (any SBJAIGuidedReasoning)?
    private let history = SBJAIGuidedHistory()
    var guidedConversation: SBJAIGuidedConversation { history.conversation }

    private func bindHistory(to documentID: String?) {
        guard guidedReasoning != nil else { return }
        history.bind(to: documentID)
    }

    private func finishGuidedProposal(_ status: SBJAIGuidedConversation.Turn.Status) {
        guard guidedReasoning != nil else { return }
        let current = snapshot()
        history.finishProposal(id: requestState.turnID, status: status, documentID: current?.id, revision: current?.revision)
    }
    private var snapshot: @MainActor () -> SBJAssistantDocument<Root>? { context.document.read }
    private var diagnostic: (@MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void)? { context.callbacks.diagnostic }
    var instructions: String { context.instructions().base }
    private var domainInstructions: String { context.configuration.domainInstructions }
    private var backend: any SBJAIBackend { context.backend }
    private var evaluationContextMode: SBJAIEvaluationContextMode = .automatic

    func configureEvaluationContext(_ mode: SBJAIEvaluationContextMode) -> Bool {
        guard !isActive, !requestState.isResponding, sessionState.session == nil, preparation.task == nil else { return false }
        if context.configuration.reasoning.strategy.usesGuidedReasoning {
            // Native session schema overrides are not guided projection controls.
            if case .automatic = mode { return true }
            return false
        }
        evaluationContextMode = mode
        return true
    }
    private var structuralEncoding: any SBJStructuralEncoding { context.configuration.structure.encoding }
    private var traversalOptions: SBJTraversalOptions { context.configuration.structure.traversalOptions }
    private let preparation: SBJAISessionPreparation
    // A native tool may suspend while the presentation reviews a proposal.
    // Scope the waiter and tool adapters to this request/session, not the model's text.
    private let mutationWaiter = SBJAIMutationWaiter()
    private var mutationAttempted = false
    private var mutationDenied = false
    private var mutationCommittedVersion: SBJAIDocumentVersion?

    init(context: SBJAIContext<Root>) {
        self.context = context
        self.guidedReasoning = context.configuration.reasoning.strategy.resolve(using: context.backend)
        self.preparation = SBJAISessionPreparation(modelIsPrepared: context.modelIsPrepared)
        self.transaction = SBJAssistantTransaction(document: context.document)
    }

    func reportError(_ message: String) {
        messages.append(.init(speaker: .error, text: message))
    }

    func displayError(_ message: String) -> String { context.callbacks.displayError(message) }

    func activate() {
        guard !isActive else { return }
        isActive = true
        audit.reset()
        history.reset()
        sessionState.completedTranscript = nil
        messages = []
        diagnosticsState.frameworkTranscript = nil
        prewarm()
    }

    func startNewSession() {
        guard isActive else { return }
        invalidateRequest()
        clearDocumentContext()
        history.reset()
        audit.reset()
        messages.removeAll()
        requestState.resetTurnIdentity()
        feedback.deleteAll()
        prewarm()
    }

    func deactivate() {
        guard isActive || sessionState.session != nil || sessionState.structureContext != nil else { return }
        invalidateRequest()
        isActive = false
        audit.reset()
        clearDocumentContext()
        history.reset()
    }

    /// Native tools capture an immutable snapshot for one document version.
    /// A different document/revision requires a new snapshot and session.
    func synchronize() {
        if let review = commands?.pendingReview, review.id == requestState.turnID {
            let current = snapshot()
            if current?.id != review.selection.documentID || current?.revision != review.selection.revision {
                commands?.discardReview(id: review.id)
            }
        }
        guard !isCommitting else { return }
        defer { audit.bind(snapshot()?.id) }
        if transaction.synchronize() {
            auditEvent("Actor invalidated stale candidate; no commit.", status: "discarded")
            finishGuidedProposal(.discarded)
            let documentChanged = sessionState.sessionDocument?.id != snapshot()?.id
            invalidateRequest()
            clearDocumentContext()
            if documentChanged {
                messages = []
                bindHistory(to: snapshot()?.id)
            }
            else { messages.append(.init(speaker: .error, text: "The document changed. Please request the edit again.")) }
            return
        }
        // History is scoped independently of a prepared snapshot, which is
        // cleared after an approved mutation or a same-document revision.
        if guidedReasoning != nil, let historicalID = history.documentID,
           historicalID != snapshot()?.id {
            bindHistory(to: snapshot()?.id)
            messages = []
        }
        guard let previous = sessionState.sessionDocument else { return }
        let current = snapshot().map(SBJAIDocumentVersion.init)
        guard current != previous else { return }
        // The approved write is the only allowed version transition during a turn.
        if requestState.isResponding, let committed = mutationCommittedVersion, current == committed { return }
        let wasResponding = requestState.isResponding
        invalidateRequest()
        clearDocumentContext()
        if current?.id != previous.id {
            messages = []
        } else if wasResponding {
            messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
        }
    }
    /// Common transaction entry point for deterministic mutation adapters.
    @discardableResult
    func stageMutation(document: SBJAssistantDocument<Root>, location: [String], replacement: Any) throws -> SBJStructuralChangeSummary {
        guard isActive else { throw SBJAssistantTransaction<Root>.Failure.notWritable }
        let summary = try transaction.stage(document: document, location: location, replacement: replacement, options: traversalOptions, encoding: structuralEncoding)
        auditProposal(summary)
        return summary
    }

    private func auditProposal(_ summary: SBJStructuralChangeSummary) {
        let changes = summary.changes.map { "\($0.field)\n  Current: \($0.oldValue)\n  Proposed: \($0.proposedValue)" }.joined(separator: "\n")
        auditEvent("Actor staged validated candidate \(summary.id); awaiting human confirmation.\n" + changes, status: "proposal")
    }

    /// Stage one checked edit and suspend the native tool until the user has
    /// reviewed it and (if approved) the host has accepted the committed content.
    func requestLeafMutation(document: SBJAssistantDocument<Root>, context: SBJSemanticReadSnapshot,
                             path: [String], value: String) async throws -> String {
        guard !mutationAttempted else { throw SBJLeafMutationError.resolution(SBJSemanticReadResult.error(SBJAINativeToolGuidance.duplicateMutation)) }
        let proposal = try SBJLeafMutation.prepare(document.content, snapshot: context, keyPath: path, value: value)
        return try await requestMutation(document: document, proposal: proposal)
    }

    func requestCollectionMutation(document: SBJAssistantDocument<Root>, context: SBJSemanticReadSnapshot,
                                   request: SBJCollectionMutationRequest) async throws -> String {
        guard !mutationAttempted else { throw SBJLeafMutationError.resolution(SBJSemanticReadResult.error(SBJAINativeToolGuidance.duplicateMutation)) }
        switch try SBJCollectionMutation.prepare(document.content, snapshot: context, request: request) {
        case .count(let count): return "value: \(count)"
        case .proposal(let proposal): return try await requestMutation(document: document, proposal: proposal)
        }
    }

    private func requestMutation(document: SBJAssistantDocument<Root>, proposal: SBJLeafMutation.Proposal) async throws -> String {
        guard let current = snapshot(), SBJAIDocumentVersion(current) == SBJAIDocumentVersion(document) else {
            throw SBJAssistantTransaction<Root>.Failure.staleProposal
        }
        guard allowsMutation(for: current), allowsMutation(for: document) else {
            mutationAttempted = true
            mutationDenied = true
            diagnosticsState.executionDiagnostics.append("Execution authorization denied; no changes applied.")
            auditEvent("Actor denied mutation authorization; no changes applied.", status: "denied")
            return SBJAINativeToolGuidance.mutationDenied
        }
        let id = UUID()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                do {
                    _ = try stageMutation(document: document, location: proposal.location,
                                          replacement: proposal.replacement)
                    mutationAttempted = true
                    mutationWaiter.install(id: id, continuation: continuation)
                } catch { continuation.resume(throwing: error) }
            }
        } onCancel: { [weak self] in
            Task { @MainActor in self?.cancelMutationWaiter(id: id) }
        }
    }

    private func finishMutation(_ result: Result<String, any Error>) {
        mutationWaiter.finish(result)
    }

    private func cancelMutationWaiter(id: UUID) {
        guard mutationWaiter.matches(id) else { return }
        transaction.discardPending()
        finishMutation(.failure(CancellationError()))
    }

    func approve() {
        guard canApprove, pendingProposal != nil else { return }
        let request = requestState.generation
        let documentID = snapshot()?.id
        auditEvent("Human approved proposal \(pendingProposal?.id ?? "unknown").")
        transaction.approve { [weak self] outcome in
            guard let self, self.isActive, self.requestState.generation == request else { return }
            guard self.snapshot()?.id == documentID else {
                self.auditEvent("Approval outcome: source document changed.", status: "approval failed")
                self.finishMutation(.failure(SBJAssistantTransaction<Root>.Failure.staleProposal))
                return
            }
            switch outcome {
            case .applied:
                self.mutationCommittedVersion = self.snapshot().map(SBJAIDocumentVersion.init)
                self.auditEvent("Actor committed confirmed content; resulting revision: \(self.snapshot()?.revision ?? -1). Application storage outcome is outside this receipt.", status: "applied")
                self.finishGuidedProposal(.applied)
                self.emit("proposal.applied")
                self.messages.append(.init(speaker: .assistant, text: "Changes applied."))
                self.finishMutation(.success(SBJAINativeToolGuidance.mutationApplied))
                if !self.requestState.isResponding { self.clearDocumentContext() }
            case .failed(let error):
                self.auditEvent("Actor rejected commit: \(String(reflecting: error))", status: "approval failed")
                self.finishGuidedProposal(.approvalFailed)
                self.emit("proposal.approvalFailed")
                self.messages.append(.init(speaker: .error, text: error.localizedDescription))
                self.finishMutation(.failure(error))
            case .rejected: break
            }
        }
    }
    func reject() {
        guard isActive, transaction.reject() != nil else { return }
        auditEvent("Human rejected proposal; candidate discarded.", status: "rejected")
        finishGuidedProposal(.rejected)
        emit("proposal.rejected")
        messages.append(.init(speaker: .assistant, text: "Proposed changes cancelled."))
        finishMutation(.success(SBJAINativeToolGuidance.mutationRejected))
    }

    /// Prepare the exact session that will handle the next request. Safe before
    /// activation and during a conversation; unavailable, busy, or already-created
    /// sessions are left alone. This is a best-effort hint, not a readiness guarantee.
    func prewarm() {
        guard availabilityState == .ready, !requestState.isResponding, !isCommitting, pendingProposal == nil else { return }
        synchronize()
        guard let source = snapshot(), availabilityState.canPrewarm(
            hasSession: sessionState.session != nil || (guidedReasoning != nil && sessionState.sessionInstructions != nil), isResponding: requestState.isResponding
        ) else { return }
        // The actual session is created only after the native tokenizer has
        // selected a structural representation that leaves space for inference.
        do { _ = try startPreparation(for: source.detached()) }
        catch { diagnosticsState.executionDiagnostics.append(error.localizedDescription) }
    }

    private func startPreparation(for document: SBJAssistantDocument<Root>) throws -> Task<Void, Error>? {
        let version = SBJAIDocumentVersion(document)
        bindHistory(to: version.id)
        if sessionState.sessionDocument != version {
            clearDocumentContext()
            try sessionState.bind(document: document, options: traversalOptions)
        }
        if sessionState.session != nil { return nil }
        if let task = preparation.task { return task }
        guard let context = sessionState.structureContext else { throw SBJSemanticReadError.noDocument }
        if guidedReasoning != nil { return startGuidedPreparation(for: document, snapshot: context, version: version) }
        let toolID = UUID()
        sessionState.sessionToolID = toolID
        let tools = sessionTools(context, document: document, id: toolID)
        if let instructions = sessionState.sessionInstructions {
            installSession(tools: tools, text: instructions)
            return nil
        }
        return preparation.start { [weak self] id in
            guard let self else { throw CancellationError() }
            let preparationStarted = ContinuousClock.now
            try await self.preparation.prepareModel(using: self.backend, id: id)
            let modelDuration = preparationStarted.duration(to: .now)
            let semanticStarted = ContinuousClock.now
            do { try await self.context.configuration.reasoning.semanticMatching.prepare() }
            catch is CancellationError { throw CancellationError() }
            catch { try Task.checkCancellation() } // Structural discovery remains available.
            let semanticDuration = semanticStarted.duration(to: .now)
            let preflightStarted = ContinuousClock.now
            let instructionPreparation = SBJAIInstructionPreparation(contextProvider: self.context, evaluationContextMode: self.evaluationContextMode)
            let selected: (text: String, diagnostics: [String])
            do {
                selected = try await instructionPreparation.prepare(context, tools: tools)
            } catch let failure as SBJAIInstructionBudgetFailure {
                guard self.preparation.isCurrent(id), self.sessionState.sessionDocument == version,
                      self.snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                self.diagnosticsState.tokenDiagnostics = failure.diagnostics
                throw failure
            }
            try Task.checkCancellation()
            guard self.preparation.isCurrent(id), self.sessionState.sessionDocument == version,
                  self.snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
            self.sessionState.sessionInstructions = selected.text
            self.diagnosticsState.tokenDiagnostics = selected.diagnostics + [
                "Session model preparation/check duration: \(modelDuration)",
                "Semantic matching preparation: \(self.context.configuration.reasoning.semanticMatching.name), \(semanticDuration)",
                "Session token preflight duration: \(preflightStarted.duration(to: .now))"
            ]
            self.installSession(tools: tools, text: selected.text)
        }
    }

    private func startGuidedPreparation(for document: SBJAssistantDocument<Root>, snapshot: SBJSemanticReadSnapshot,
                                        version: SBJAIDocumentVersion) -> Task<Void, Error>? {
        if sessionState.sessionInstructions != nil { return nil }
        return preparation.start { [weak self] id in
            guard let self else { throw CancellationError() }
            try await self.preparation.prepareModel(using: self.backend, id: id)
            do { try await self.context.configuration.reasoning.semanticMatching.prepare() }
            catch is CancellationError { throw CancellationError() }
            catch { try Task.checkCancellation() }
            try Task.checkCancellation()
            guard self.preparation.isCurrent(id), self.sessionState.sessionDocument == version,
                  self.snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
            // Preview only: each guided inference constructs its own bounded projection.
            self.sessionState.sessionInstructions = SBJAIInterpretationRequest(expression: "", domain: self.domainInstructions,
                index: snapshot.guidedSemanticIndex,
                candidates: [], declarationLimit: 100).instructions
            self.diagnosticsState.tokenDiagnostics = ["Reasoning strategy: guided (bounded semantic conversation; no native session)."]
        }
    }

    private func allowsMutation(for document: SBJAssistantDocument<Root>) -> Bool {
        context.document.supportsCommit && document.allowsEditing && document.content is any SBJMutableStructure
    }

    func sessionTools(_ context: SBJSemanticReadSnapshot, document: SBJAssistantDocument<Root>, id: UUID) -> any SBJAISessionTools {
        let version = SBJAIDocumentVersion(document)
        let current: @MainActor @Sendable () -> Bool = { [weak self] in
            guard let self else { return false }
            return self.sessionState.sessionToolID == id && self.isActive && self.requestState.isResponding && !self.mutationAttempted &&
                self.snapshot().map(SBJAIDocumentVersion.init) == version
        }
        let trace = SBJAIToolTrace()
        diagnosticsState.toolTrace = trace
        let encoding = structuralEncoding
        let leaf: @MainActor @Sendable ([String], String) async throws -> String
        let collection: @MainActor @Sendable (SBJCollectionMutationRequest) async throws -> String
        leaf = { [weak self] path, value in
            guard let self, current(), !Task.isCancelled else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
            return try await self.requestLeafMutation(document: document, context: context, path: path, value: value)
        }
        collection = { [weak self] request in
            guard let self, current(), !Task.isCancelled else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
            return try await self.requestCollectionMutation(document: document, context: context, request: request)
        }
        return backend.makeTools(.init(snapshot: context, semanticMatching: self.context.configuration.reasoning.semanticMatching, isCurrent: current, structuralEncoding: encoding,
                                       trace: trace, leafMutation: leaf, collectionMutation: collection))
    }

    private func installSession(tools: any SBJAISessionTools, text: String) {
        diagnosticsState.registeredToolNames = tools.descriptors.map(\.name)
        let next = sessionState.install(tools: tools, instructions: text)
        diagnosticsState.recordNativeToolDiagnostics(next.history, expected: diagnosticsState.registeredToolNames)
        diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Native tool definition:") }
        diagnosticsState.tokenDiagnostics += next.history.toolDefinitionDiagnostics
        let started = ContinuousClock.now
        next.prewarm()
        diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Native prewarm hint duration:") }
        diagnosticsState.tokenDiagnostics.append("Native prewarm hint duration: \(started.duration(to: .now))")
    }

    private func conversationSession(for document: SBJAssistantDocument<Root>) async throws -> any SBJAISession {
        let preparation = try startPreparation(for: document)
        try await preparation?.value
        try Task.checkCancellation()
        guard sessionState.sessionDocument == SBJAIDocumentVersion(document), let session = sessionState.session else { throw CancellationError() }
        return session
    }

    var canPrintInstructions: Bool { hasDocument && !requestState.isResponding }

    /// Inspect the exact candidate instructions, even before native session installation.
    /// Local conversation diagnostic only; do not send to the model or feedback collector.
    func printInstructions() {
        guard canPrintInstructions, let source = snapshot() else { return }
        do {
            let document = try source.detached()
            let context: SBJSemanticReadSnapshot
            if sessionState.sessionDocument == SBJAIDocumentVersion(document), let existing = sessionState.structureContext {
                context = existing
            } else {
                context = try SBJSemanticReadSnapshot(instance: document.content, traversalOptions: traversalOptions)
            }
            if guidedReasoning != nil {
                let preview = SBJAIInterpretationRequest(expression: "", domain: domainInstructions,
                    index: context.guidedSemanticIndex,
                    candidates: [], declarationLimit: 100)
                messages.append(.init(speaker: .diagnostic, text: "Guided instruction preview (projection varies per request):\n" + preview.instructions))
                return
            }
            let text = sessionState.sessionDocument == SBJAIDocumentVersion(document) ? (sessionState.sessionInstructions ?? self.context.instructions().complete(snapshot: context)) : self.context.instructions().complete(snapshot: context)
            messages.append(.init(speaker: .diagnostic, text: text))
        } catch {
            messages.append(.init(speaker: .diagnostic, text: error.localizedDescription))
        }
    }

    private enum StructuralContextError: LocalizedError {
        case mutationTurnExceeded
        var errorDescription: String? {
            "The model ran out of context after a mutation request. The review outcome is shown in the conversation; the request was not replayed."
        }
    }

    func submit(_ text: String) {
        let question = text
        // Do not accept a new request while a prior native request is active.
        guard !requestState.isResponding else { return }
        synchronize()
        guard canSubmit, !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let source = snapshot() else { return }
        let document: SBJAssistantDocument<Root>
        do { document = try source.detached() }
        catch { messages.append(.init(speaker: .error, text: error.localizedDescription)); return }
        let version = SBJAIDocumentVersion(document)
        mutationAttempted = false
        mutationDenied = false
        mutationCommittedVersion = nil
        let request = requestState.begin()
        let guidedTrace = guidedReasoning == nil ? nil : SBJAIGuidedRequestTrace()
        diagnosticsState.beginTurn(guidedTrace: guidedTrace)
        audit.bind(version.id)
        audit.begin(id: requestState.turnID, expression: question, revision: version.revision,
                    provider: backend.providerName, strategy: guidedReasoning == nil ? "native tools" : "guided",
                    build: SBJAIBuildIdentity.diagnostic)
        auditEvent("Configuration: encoding \(structuralEncoding.name); semantic matching \(context.configuration.reasoning.semanticMatching.name); automatic hints \(context.configuration.reasoning.automaticRetrievalHints).")
        let capabilities = backend.capabilityDiagnostics
        if !capabilities.isEmpty { auditEvent("Provider capabilities:\n" + capabilities.joined(separator: "\n")) }
        messages.append(.init(speaker: .user, text: question))
        requestState.run(request) { [weak self] in
            guard let self, self.requestState.generation == request, !Task.isCancelled else { return }
            let started = ContinuousClock.now
            var failedTranscript: String?
            var latestSession: (any SBJAISession)?
            var retainGuidedProposal = false
            defer {
                if self.requestState.generation == request {
                    if !retainGuidedProposal {
                        self.transaction.discardPending()
                        self.commands?.discardReview(id: self.requestState.turnID)
                    }
                    self.finishMutation(.failure(CancellationError()))
                    self.requestState.finish(request)
                    let latest = latestSession.map { $0.history.diagnosticText } ?? self.sessionState.completedTranscript.map { $0.diagnosticText }
                    let transcripts = [failedTranscript.map { "Before recovery:\n" + $0 }, latest.map { failedTranscript == nil ? $0 : "After recovery:\n" + $0 }].compactMap { $0 }
                    // Preserve the request evidence before a committed write invalidates its prepared context.
                    let auditDetails = self.frameworkDiagnostics + (guidedTrace?.lines ?? []) +
                        ["Request duration: \(started.duration(to: .now))"]
                    let auditStatus = self.audit.turns.last(where: { $0.id == self.requestState.turnID })?.status ?? "finished"
                    self.audit.capture(self.requestState.turnID, diagnostics: auditDetails,
                        transcript: transcripts.isEmpty ? nil : transcripts.joined(separator: "\n\n"),
                        status: auditStatus == "responding" ? "finished" : auditStatus)
                    // A committed mutation must never leave a session backed by the old snapshot.
                    if self.mutationCommittedVersion != nil {
                        let trace = self.diagnosticsState.executionDiagnostics
                        self.clearDocumentContext()
                        self.diagnosticsState.executionDiagnostics = trace
                    }
                    self.mutationCommittedVersion = nil
                    // Do not publish a previous document's trace after a version change.
                    if let guidedTrace, self.snapshot().map(SBJAIDocumentVersion.init) == version {
                        self.diagnosticsState.executionDiagnostics += guidedTrace.lines
                    }
                    self.diagnosticsState.activeGuidedTrace = nil
                    self.diagnosticsState.frameworkTranscript = transcripts.isEmpty ? nil : transcripts.joined(separator: "\n\n")
                    self.diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request duration:") }
                    self.diagnosticsState.tokenDiagnostics.append("Latest request duration: \(started.duration(to: .now))")
                }
            }
            do {
                // The host may change documents before this task starts. Never
                // build or answer against a stale captured document version.
                guard self.snapshot().map(SBJAIDocumentVersion.init) == version else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed before the query. Ask again."))
                    return
                }
                if let guided = self.guidedReasoning {
                    retainGuidedProposal = try await SBJAIGuidedRequestTrace.$current.withValue(guidedTrace) {
                        try await self.runGuidedTurn(question, document: document, version: version, request: request, strategy: guided)
                    }
                    return
                }
                var session = try await self.conversationSession(for: document)
                latestSession = session
                self.auditEvent("Native session prepared; context recovery permits at most one retry and never replays a staged mutation.")
                self.diagnosticsState.tokenDiagnostics.removeAll {
                    $0.hasPrefix("Latest user question:") || $0.hasPrefix("Latest submitted prompt:") || $0.hasPrefix("Latest retry prompt:") || $0.hasPrefix("Latest automatic retrieval:")
                }
                if let questionTokens = try? await self.backend.tokenCount(for: question) {
                    guard self.requestState.generation == request, !Task.isCancelled else { return }
                    self.diagnosticsState.evaluationMetrics.questionTokens = questionTokens
                    self.diagnosticsState.tokenDiagnostics.append("Latest user question: \(questionTokens) tokens")
                }
                let prompt = try await self.augmentedPrompt(question)
                if let promptTokens = try await sbjAIOptionalMetric({ try await self.backend.tokenCount(for: prompt) }) {
                    guard self.requestState.generation == request, !Task.isCancelled else { return }
                    self.diagnosticsState.evaluationMetrics.promptTokens = promptTokens
                    self.diagnosticsState.tokenDiagnostics.append("Latest submitted prompt: \(promptTokens) tokens")
                }
                guard self.requestState.generation == request, !Task.isCancelled else { return }
                guard self.snapshot().map(SBJAIDocumentVersion.init) == version else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed before the query. Ask again."))
                    return
                }
                self.diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request error:") || $0.hasPrefix("Latest turn tool diagnostics:") || $0.hasPrefix("Latest response tool markup:") || $0.hasPrefix("Native transcript may omit") }
                self.diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Latest inference attempt ") || $0.hasPrefix("Context recovery:") }
                let response: String
                do {
                    response = try await self.respond(session, prompt: prompt, attempt: 1, request: request)
                } catch {
                    guard self.backend.contextLimit(for: error) != nil else { throw error }
                    // Never replay a turn that has already staged a mutation.
                    if self.mutationAttempted { throw StructuralContextError.mutationTurnExceeded }
                    guard self.requestState.generation == request, !Task.isCancelled else { return }
                    guard self.snapshot().map(SBJAIDocumentVersion.init) == version else {
                        self.discardStaleDocument(version)
                        self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
                        return
                    }
                    failedTranscript = session.history.diagnosticText
                    // Only the last successful transcript is eligible for replay.
                    // The failed prompt and its partial tool activity are excluded.
                    let previous = self.sessionState.completedTranscript ?? session.initialHistory
                    if let condensed = previous.recoveryHistory() {
                        self.diagnosticsState.tokenDiagnostics.append("Context recovery: reduced retained conversation from \(previous.entryCount) to \(condensed.entryCount) entries.")
                        self.sessionState.completedTranscript = condensed
                    } else if self.sessionState.completedTranscript == nil, let context = self.sessionState.structureContext {
                        // On the first turn there is no conversation to preserve.
                        // A provider transcript otherwise retains its original instructions.
                        let minimal = self.context.instructions().reduced(snapshot: context, rootLimit: 0)
                        guard self.sessionState.sessionInstructions != minimal || prompt != question else {
                            self.diagnosticsState.tokenDiagnostics.append("Context recovery: skipped; already minimal with no completed turns.")
                            failedTranscript = nil
                            throw error
                        }
                        self.sessionState.sessionInstructions = minimal
                        self.diagnosticsState.tokenDiagnostics.append("Context recovery: fresh session with root discovery only; domain retained.")
                    } else {
                        self.diagnosticsState.tokenDiagnostics.append("Context recovery: skipped; no completed turns to remove.")
                        failedTranscript = nil
                        throw error
                    }
                    self.sessionState.invalidateSession()
                    latestSession = nil
                    session = try await self.conversationSession(for: document)
                    latestSession = session
                    self.emit("session.rollover")
                    if let retryTokens = try? await self.backend.tokenCount(for: question) {
                        guard self.requestState.generation == request, !Task.isCancelled else { return }
                        self.diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Latest retry prompt:") }
                        self.diagnosticsState.evaluationMetrics.retryPromptTokens = retryTokens
                        self.diagnosticsState.tokenDiagnostics.append("Latest retry prompt: \(retryTokens) tokens")
                    }
                    // Exactly one retry. A second context error reaches the outer catch.
                    response = try await self.respond(session, prompt: question, attempt: 2, request: request)
                }
                guard self.requestState.generation == request, !Task.isCancelled else { return }
                guard self.snapshot().map(SBJAIDocumentVersion.init) == (self.mutationCommittedVersion ?? version) else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
                    return
                }
                self.sessionState.completedTranscript = session.history
                self.diagnosticsState.recordNativeToolDiagnostics(session.history, expected: self.diagnosticsState.registeredToolNames)
                self.diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Latest turn tool diagnostics:") || $0.hasPrefix("Latest response tool markup:") || $0.hasPrefix("Native transcript may omit") }
                self.diagnosticsState.tokenDiagnostics += session.history.turnDiagnostics(response: response)
                self.auditEvent("Presented response:\n" + (self.mutationDenied ? SBJAINativeToolGuidance.editingDenied : response), status: self.mutationDenied ? "denied" : nil)
                self.messages.append(.init(speaker: .assistant, text: self.mutationDenied ? SBJAINativeToolGuidance.editingDenied : response))
            } catch {
                guard self.requestState.generation == request, !Task.isCancelled else { return }
                self.sessionState.invalidateSession()
                if let latestSession {
                    self.diagnosticsState.recordNativeToolDiagnostics(latestSession.history, expected: self.diagnosticsState.registeredToolNames)
                    self.diagnosticsState.tokenDiagnostics.append("Native transcript may omit the failed turn; use the direct execution trace for actual invocations.")
                }
                self.diagnosticsState.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request error:") }
                self.diagnosticsState.tokenDiagnostics.append("Latest request error: \(String(reflecting: error))")
                self.auditEvent("Request error: \(String(reflecting: error))", status: self.mutationCommittedVersion == nil ? "failed" : "applied; subsequent inference failed")
                if self.snapshot().map(SBJAIDocumentVersion.init) != (self.mutationCommittedVersion ?? version) {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again."))
                } else {
                    self.emit("request.failed")
                    if self.mutationDenied {
                        self.messages.append(.init(speaker: .assistant, text: SBJAINativeToolGuidance.editingDenied))
                    } else if error is SBJAIGuidedDeadline.Expired {
                        self.diagnosticsState.evaluationMetrics.guidedDeadlineExpired = true
                        self.messages.append(.init(speaker: .error, text: "The guided request exceeded its time budget. No changes were applied."))
                    } else if let details = self.backend.contextLimit(for: error) {
                        self.messages.append(.init(speaker: .error, text:
                            "Model context exceeded (\(details.tokenCount) tokens; limit \(details.contextSize)). Instructions, tools, conversation and read results share this limit. The current context leaves insufficient room for generation. Try a more compact encoding or a model with a larger context window."))
                    } else {
                        self.messages.append(.init(speaker: .error, text: error.localizedDescription))
                    }
                }
            }
        }
    }

    /// Guided turns use the same lifecycle and transaction, but do not create a native
    /// session or pretend to have native tool history. History is reference data.
    private func runGuidedTurn(_ question: String, document: SBJAssistantDocument<Root>,
                               version: SBJAIDocumentVersion, request: Int,
                               strategy: any SBJAIGuidedReasoning) async throws -> Bool {
        let duration = Duration.seconds(60)
        let deadline = ContinuousClock.now.advanced(by: duration)
        auditEvent("Actor resource limits: guided cooperative deadline \(duration); provider context budget applies. Automatic retrieval hints: \(context.configuration.reasoning.automaticRetrievalHints).")
        return try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
            let preparation = try startPreparation(for: document)
            try await preparation?.value
            try SBJAIGuidedDeadline.check()
            guard requestState.generation == request, snapshot().map(SBJAIDocumentVersion.init) == version,
                  let structure = sessionState.structureContext else { throw CancellationError() }
            let started = ContinuousClock.now
            let memberIndex = try await SBJAIRuntimeMemberIndex.build(snapshot: structure)
            let retrieval = context.configuration.reasoning.semanticMatching
            let addresses = context.configuration.reasoning.automaticRetrievalHints ? try await memberIndex.retrievalAddresses(index: structure.guidedSemanticIndex, strategy: retrieval) : []
            SBJAIGuidedRequestTrace.record("Unified semantic retrieval: \(structure.guidedSemanticIndex.entries.count) templates, \(addresses.count) realized addresses.")
            let candidates: [SBJAISemanticIndex.Candidate]
            if !context.configuration.reasoning.automaticRetrievalHints {
                candidates = []
            } else {
                do {
                    let result = try await structure.guidedSemanticIndex.search(question, limit: 8, strategy: context.configuration.reasoning.semanticMatching, addresses: addresses)
                    candidates = result.candidates
                    SBJAIGuidedRequestTrace.record("Initial retrieval: \(result.strategy), top 8 requested.")
                } catch is CancellationError { throw CancellationError() }
                catch {
                    SBJAIGuidedRequestTrace.record("Initial semantic retrieval unavailable; use structural discovery: \(String(describing: error))")
                    candidates = []
                }
            }
            try SBJAIGuidedDeadline.check()
            guard requestState.generation == request, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
            diagnosticsState.evaluationMetrics.retrievalSeconds = SBJAIEvaluation.seconds(started.duration(to: .now))
            diagnosticsState.evaluationMetrics.retrievalCandidates = candidates
            let writable = allowsMutation(for: document)
            SBJAIGuidedRequestTrace.record("Editing authority: allowed=\(writable); documentAllowsEditing=\(document.allowsEditing); commitConfigured=\(context.document.supportsCommit); mutableRoot=\(document.content is any SBJMutableStructure).")
            let stage: (@MainActor ([String], String) throws -> SBJStructuralChangeSummary)?
            if writable {
                stage = { [self] path, value in
                    try SBJAIGuidedDeadline.check()
                    guard requestState.generation == request, isActive, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                    let proposal = try SBJLeafMutation.prepare(document.content, snapshot: structure, keyPath: path, value: value)
                    return try stageMutation(document: document, location: proposal.location, replacement: proposal.replacement)
                }
            } else { stage = nil }
            let authorization = context.configuration.reasoning.methodAuthorization
            var methodIntents: [[String]: [SBJAIMethodIntent]] = [:]
            for entry in structure.guidedSemanticIndex.entries where entry.kind == "method" {
                guard let method = structure.guidedSemanticIndex.method(for: entry.path) else { continue }
                methodIntents[entry.path] = SBJAIMethodIntent.allCases.filter {
                    SBJAIMethodSemantics.compatible(method, intent: $0, allowsMutation: writable) &&
                    ($0 != .command || commands != nil) && authorization(method, $0)
                }
            }
            SBJAIGuidedRequestTrace.record("Semantic methods: \(structure.guidedSemanticIndex.methodCount); with authorized execution modes: \(methodIntents.values.filter { !$0.isEmpty }.count).")
            let execution = SBJAIGuidedExecution(snapshot: structure, strategy: strategy, matching: context.configuration.reasoning.semanticMatching,
                encoding: structuralEncoding, isCurrent: { [self] in
                    requestState.generation == request && isActive && !Task.isCancelled && snapshot().map(SBJAIDocumentVersion.init) == version
                }, stageMutation: stage, methodIntents: methodIntents, executeMethod: { [self] path, decision, intent in
                    try SBJAIGuidedDeadline.check()
                    guard requestState.generation == request, isActive, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                    return try SBJAIMethodExecution.invoke(root: document.content, snapshot: structure, decision: decision,
                        resolvedPath: path, intent: intent, allowsMutation: writable, authorization: authorization,
                        encoding: structuralEncoding, isolation: document.isolation) { candidate, changes in
                            guard requestState.generation == request, isActive, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                            let summary = try transaction.stageCandidate(document: document, candidate: candidate, changes: changes)
                            auditProposal(summary)
                        }
                }, proposeCommand: { [self] path, decision in
                    try SBJAIGuidedDeadline.check()
                    guard requestState.generation == request, isActive, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                    guard let commands, let method = structure.guidedSemanticIndex.method(for: decision.path),
                          SBJAIMethodSemantics.compatible(method, intent: .command, allowsMutation: false),
                          authorization(method, .command) else { throw SBJAICommandExecution.Failure.unauthorized }
                    let selection = try SBJAICommandProposal.prepare(root: document.content, snapshot: structure,
                        method: method, decision: decision, resolvedPath: path, documentID: document.id,
                        revision: document.revision, id: requestState.turnID)
                    try commands.propose(selection, isCurrent: { [weak self] in
                        guard let self else { return false }
                        return self.isActive && self.requestState.generation == request &&
                            self.snapshot().map(SBJAIDocumentVersion.init) == version && authorization(method, .command)
                    })
                    let journal = audit
                    commands.observeAudit(id: selection.id) { [weak journal] text, status in
                        journal?.event(selection.id, text, status: status)
                    }
                    return "External command proposed. No device operation has been dispatched."
                }, maxAttempts: 3)
            let conversation = history.conversation
            let executionStarted = ContinuousClock.now
            let outcome = try await execution.run(expression: question, domain: domainInstructions, allowsMutation: writable, candidates: candidates, conversation: conversation, memberIndex: memberIndex, automaticHints: context.configuration.reasoning.automaticRetrievalHints)
            try SBJAIGuidedDeadline.check()
            guard requestState.generation == request, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
            diagnosticsState.executionDiagnostics += outcome.attempts.enumerated().map { index, attempt in
                "Guided attempt \(index + 1): \(attempt.decision.map { "\($0.action.rawValue) \($0.path)" } ?? "no decision"); \(attempt.feedback)"
            }
            diagnosticsState.executionDiagnostics.append("Guided outcome: \(outcome.status.rawValue)")
            auditEvent("Actor outcome: \(outcome.status.rawValue)\nResolved path: \(outcome.path)\nEvidence or feedback: \(outcome.evidence)", status: outcome.status.rawValue)
            if let evidence = outcome.evidencePresentation { diagnosticsState.executionDiagnostics.append(evidence) }
            diagnosticsState.executionDiagnostics.append("Guided historical context: \(conversation.turns.count) retained turns, \(conversation.omittedTurns) omitted, \(conversation.promptData.utf8.count) UTF-8 bytes.")
            let executionSeconds = SBJAIEvaluation.seconds(executionStarted.duration(to: .now))
            @MainActor
            func observe(answer: String?, synthesisSeconds: Double?) {
                diagnosticsState.evaluationMetrics.guided = .init(status: outcome.status.rawValue,
                    decision: outcome.attempts.last?.decision, resolvedPath: outcome.path,
                    evidence: [.response, .denied].contains(outcome.status) ? "" : outcome.evidence, attempts: outcome.attempts.count, answer: answer,
                    executionSeconds: executionSeconds, synthesisSeconds: synthesisSeconds)
            }
            observe(answer: nil, synthesisSeconds: nil)
            @MainActor
            func record(_ status: SBJAIGuidedConversation.Turn.Status, answer: String) {
                auditEvent("Presented response:\n" + answer)
                history.conversation.append(id: requestState.turnID, revision: version.revision, expression: question,
                    decision: outcome.attempts.last?.decision, path: outcome.path, evidence: [.response, .denied].contains(status) ? "" : outcome.evidence,
                    answer: answer, status: status)
            }
            switch outcome.status {
            case .commandProposal:
                let answer = "Review the external command before dispatch. No device operation has been dispatched."
                messages.append(.init(speaker: .assistant, text: answer))
                record(.commandProposed, answer: answer)
                return true
            case .proposal:
                // The normal review UI owns approval. Keep the proposal after this turn
                // completes, and do not claim a commit or launch further inference.
                let answer = "Review the proposed changes before applying them.\n" + outcome.evidence
                messages.append(.init(speaker: .assistant, text: answer))
                record(.proposed, answer: answer)
                return true
            case .read:
                let answer: String
                if let direct = outcome.directAnswer { answer = direct; observe(answer: direct, synthesisSeconds: nil) }
                else {
                    // The original expression, resolved path and typed executor evidence
                    // are sufficient for fresh reads. Do not carry speculative model plans
                    // into the answer as additional factual context.
                    let purpose = ""
                    let synthesized: String
                    let synthesisStarted = ContinuousClock.now
                    SBJAIGuidedRequestTrace.record("Synthesis uses current evidence and reference-only history; generated purposes, previous evidence and answers are excluded.")
                    do {
                        synthesized = try await strategy.synthesize(expression: question, domain: domainInstructions,
                            evidence: outcome.evidence, purpose: purpose, path: outcome.path, conversation: conversation.synthesisContext)
                    } catch is CancellationError { throw CancellationError() }
                    catch let error as SBJAIGuidedDeadline.Expired { throw error }
                    catch {
                        synthesized = "Unable to generate an answer: \(error.localizedDescription)"
                    }
                    try SBJAIGuidedDeadline.check()
                    guard requestState.generation == request, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                    // Host-owned execution result is always visible. The separate
                    // generated explanation is not a receipt for a state change.
                    answer = synthesized
                    observe(answer: synthesized, synthesisSeconds: SBJAIEvaluation.seconds(synthesisStarted.duration(to: .now)))
                }
                try SBJAIGuidedDeadline.check()
                guard requestState.generation == request, snapshot().map(SBJAIDocumentVersion.init) == version else { throw CancellationError() }
                let pathPrefix = outcome.path.joined(separator: " / ") + ": "
                // Preserve the original outcome for audit and history. Separate only
                // the exact host-generated prefix from direct read presentation.
                let primary = outcome.directAnswer != nil && !outcome.path.isEmpty && answer.hasPrefix(pathPrefix)
                    ? String(answer.dropFirst(pathPrefix.count)) : answer
                let executionResult = outcome.directAnswer == nil ? "Read result (no changes applied): \(outcome.evidence)" : nil
                messages.append(.init(speaker: .assistant, text: primary, evidence: outcome.evidencePresentation ?? outcome.evidence, executionResult: executionResult, keyPath: outcome.path))
                record(.read, answer: answer)
            case .clarification:
                messages.append(.init(speaker: .assistant, text: outcome.evidence))
                observe(answer: outcome.evidence, synthesisSeconds: nil)
                record(.clarification, answer: outcome.evidence)
            case .response:
                let answer = outcome.evidence
                diagnosticsState.executionDiagnostics.append("Path-independent response; no document values read.")
                messages.append(.init(speaker: .assistant, text: answer))
                observe(answer: outcome.evidence, synthesisSeconds: nil)
                record(.response, answer: answer)
            case .denied:
                let answer = outcome.evidence
                diagnosticsState.executionDiagnostics.append("Execution authorization denied; no changes applied.")
                messages.append(.init(speaker: .assistant, text: answer))
                observe(answer: answer, synthesisSeconds: nil)
                record(.denied, answer: answer)
            case .unresolved:
                messages.append(.init(speaker: .error, text: "Unable to resolve the request.\n" + outcome.evidence))
            case .stale:
                throw CancellationError()
            }
            return false
        }
    }

    private func augmentedPrompt(_ question: String) async throws -> String {
        try Task.checkCancellation()
        let request = requestState.generation
        guard context.configuration.reasoning.automaticRetrievalHints,
              !(context.configuration.reasoning.semanticMatching is SBJAINoSemanticMatching),
              let snapshot = sessionState.structureContext, question.utf8.count <= 4096 else { return question }
        let retrievalStarted = ContinuousClock.now
        let members = try await SBJAIRuntimeMemberIndex.build(snapshot: snapshot)
        let addresses = try await members.retrievalAddresses(index: snapshot.semanticIndex, strategy: context.configuration.reasoning.semanticMatching)
        let result: SBJAISemanticIndex.Result
        do { result = try await snapshot.semanticIndex.search(question, limit: 3, strategy: context.configuration.reasoning.semanticMatching, addresses: addresses) }
        catch is CancellationError { throw CancellationError() }
        catch {
            try Task.checkCancellation()
            diagnosticsState.tokenDiagnostics.append("Latest automatic retrieval: unavailable; use structural discovery.")
            return question
        }
        try Task.checkCancellation()
        guard requestState.generation == request else { throw CancellationError() }
        diagnosticsState.evaluationMetrics.retrievalSeconds = SBJAIEvaluation.seconds(retrievalStarted.duration(to: .now))
        diagnosticsState.evaluationMetrics.retrievalCandidates = result.candidates
        diagnosticsState.evaluationMetrics.suppliedCandidates = []
        // Delivery is bounded by resource budgets, not relevance cutoffs.
        let candidates = result.candidates
        guard !candidates.isEmpty else {
            diagnosticsState.tokenDiagnostics.append("Latest automatic retrieval: no candidates.")
            return question
        }
        let capacity = try await sbjAIOptionalMetric { try await backend.contextCapacity() }
        let original = try await sbjAIOptionalMetric { try await backend.tokenCount(for: question) }
        for count in stride(from: candidates.count, through: 1, by: -1) {
            let selected = Array(candidates.prefix(count))
            let prompt = SBJAIAdaptiveContext.prompt(question: question, candidates: selected)
            guard prompt.utf8.count - question.utf8.count <= 1536 else { continue }
            if let capacity, let original,
               let tokens = try await sbjAIOptionalMetric({ try await backend.tokenCount(for: prompt) }),
               tokens - original > max(1, capacity / 16) { continue }
            try Task.checkCancellation()
            guard requestState.generation == request else { throw CancellationError() }
            diagnosticsState.evaluationMetrics.suppliedCandidates = selected
            diagnosticsState.tokenDiagnostics.append("Latest automatic retrieval: \(result.strategy), \(selected.map { "\($0.path) (\($0.score))" }.joined(separator: "; "))")
            return prompt
        }
        try Task.checkCancellation()
        guard requestState.generation == request else { throw CancellationError() }
        diagnosticsState.tokenDiagnostics.append("Latest automatic retrieval: omitted for prompt budget.")
        return question
    }

    private func respond(_ session: any SBJAISession, prompt: String, attempt: Int, request: Int) async throws -> String {
        auditEvent("Native inference attempt \(attempt)\nInstructions installed for session (provider replay/hidden context may differ):\n\(sessionState.sessionInstructions ?? "not reported")\nSubmitted prompt:\n\(prompt)")
        let started = ContinuousClock.now
        let trace = diagnosticsState.toolTrace
        trace?.reset()
        if let trace { diagnosticsState.activeTraceAttempt = (trace, 0, attempt) }
        defer {
            if requestState.generation == request {
                if let trace {
                    diagnosticsState.executionDiagnostics += trace.diagnostics(from: 0, attempt: attempt)
                    diagnosticsState.evaluationToolCalls += trace.observations(attempt: attempt)
                }
                diagnosticsState.activeTraceAttempt = nil
                diagnosticsState.tokenDiagnostics.append("Latest inference attempt \(attempt) duration: \(started.duration(to: .now))")
            }
        }
        do {
            let response = try await session.respond(to: prompt)
            if requestState.generation == request { auditEvent("Native attempt \(attempt) returned:\n" + response) }
            return response
        } catch {
            if requestState.generation == request { auditEvent("Native attempt \(attempt) failed: \(String(reflecting: error))") }
            throw error
        }
    }

    private func discardStaleDocument(_ version: SBJAIDocumentVersion) {
        auditEvent("Actor stopped: source document version changed.", status: "stale")
        if audit.documentID == version.id {
            // Context invalidation may clear temporary diagnostics before the request's defer.
            auditEvent("Diagnostics before stale-context invalidation:\n" + frameworkDiagnostics.joined(separator: "\n"))
        }
        if snapshot()?.id != version.id {
            messages = []
            bindHistory(to: snapshot()?.id)
        }
        clearDocumentContext()
    }

    private func clearDocumentContext() {
        preparation.cancel()
        sessionState.clearDocument()
        diagnosticsState.clearDocument()
        audit.bind(snapshot()?.id)
    }

    private func invalidateRequest() {
        if requestState.isResponding {
            var partial = diagnosticsState.activeGuidedTrace?.lines ?? []
            if let trace = diagnosticsState.activeTraceAttempt {
                partial += trace.trace.diagnostics(from: trace.offset, attempt: trace.attempt)
            }
            auditEvent("Request invalidated; partial trace captured before cancellation.")
            let existing = audit.turns.last(where: { $0.id == requestState.turnID })?.status
            let status = mutationCommittedVersion != nil ? "applied; inference interrupted" :
                (existing == "discarded" ? "discarded" : "interrupted")
            captureAudit(status: status, additional: partial, transcript: sessionState.session?.history.diagnosticText)
        }
        if pendingProposal != nil { auditEvent("Pending candidate discarded without commit.", status: "discarded") }
        commands?.discardReview(id: requestState.turnID)
        if pendingProposal != nil { finishGuidedProposal(.discarded) }
        transaction.discardPending()
        finishMutation(.failure(CancellationError()))
        mutationAttempted = false
        mutationDenied = false
        mutationCommittedVersion = nil
        requestState.cancel()
        diagnosticsState.activeGuidedTrace = nil
        preparation.cancel()
        sessionState.invalidateSession()
    }

    func stop() {
        guard requestState.isResponding || pendingProposal != nil || commands?.pendingReview?.id == requestState.turnID else { return }
        let trace = diagnosticsState.activeTraceAttempt
        let guidedLines = diagnosticsState.activeGuidedTrace?.lines
        invalidateRequest()
        if let guidedLines {
            diagnosticsState.executionDiagnostics += guidedLines
            diagnosticsState.executionDiagnostics.append("Guided trace captured at stop; outstanding calls may still unwind.")
        }
        if let trace {
            diagnosticsState.executionDiagnostics += trace.trace.diagnostics(from: trace.offset, attempt: trace.attempt)
            diagnosticsState.evaluationToolCalls += trace.trace.observations(attempt: trace.attempt)
            diagnosticsState.executionDiagnostics.append("Tool trace captured at stop; outstanding calls may still unwind.")
        }
        diagnosticsState.activeTraceAttempt = nil
        let alreadyApplied = audit.turns.last(where: { $0.id == requestState.turnID })?.status.hasPrefix("applied") == true
        auditEvent("Human stopped request.", status: alreadyApplied ? "applied; inference stopped" : "stopped")
        emit("request.stopped")
        messages.append(.init(speaker: .assistant, text: "Request stopped."))
    }

    private func emit(_ code: String) {
        let event = SBJAssistantDiagnostic(code: code)
        feedback.record(event: event, turnID: requestState.turnID, revision: feedbackRevision)
        diagnostic?(event, requestState.turnID, feedbackRevision)
    }
}
