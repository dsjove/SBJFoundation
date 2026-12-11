import Foundation
import Observation
import SBJStructure

/// Conversational boundary. Mutation transactions are independent of native tools.
@MainActor
@Observable
final class SBJAIAssistantCoordinator<Root>: SBJAssistantCoordinating, SBJAssistantPresenting, SBJAIEvaluationObserving, SBJAIEvaluationConfiguring {
    var availabilityState: SBJAssistantState {
        context.configuration.reasoning.strategy.usesGuidedReasoning && guidedReasoning == nil ? .unsupported : backend.availabilityState
    }
    var availabilityProviderName: String? { backend.providerName }
    func availabilityMessage(for state: SBJAssistantState) -> String? { backend.availabilityMessage(for: state) }
    let feedback = SBJAssistantFeedback()
    private(set) var messages: [SBJAssistantMessage] = []
    var pendingProposal: SBJStructuralChangeSummary? { transaction.summary }
    var isPersisting: Bool { transaction.isPersisting }
    private let supportsMutation: Bool
    private let transaction: SBJAssistantTransaction<Root>
    private(set) var isResponding = false
    private(set) var isActive = false
    private(set) var currentTurnID = UUID()
    /// Available for inspection without parsing the native session transcript.
    private(set) var structureContext: SBJSemanticReadSnapshot?
    // Encoding diagnostics are properties of an immutable prepared snapshot.
    // Do not re-encode the complete model when SwiftUI reads presentation state.
    @ObservationIgnored private var snapshotDiagnosticCache: [String]?
    var frameworkDiagnostics: [String] {
        guard let snapshot = structureContext else { return [SBJAIBuildIdentity.diagnostic] + executionDiagnostics }
        let lines: [String]
        if let cached = snapshotDiagnosticCache {
            lines = cached
        } else {
            lines = snapshotDiagnostics(for: snapshot)
            snapshotDiagnosticCache = lines
        }
        return lines + tokenDiagnostics + executionDiagnostics
    }

    private func snapshotDiagnostics(for context: SBJSemanticReadSnapshot) -> [String] {
        [
            SBJAIBuildIdentity.diagnostic,
            "Guided capabilities: selectable semantic addresses, separate evidence, reference-only synthesis, full template nomenclature.",
            "Static structure: \(context.rootType), \(context.declarationCount) declarations, \(context.entries.count) snapshot nodes",
            "Structural encoding: \(structuralEncoding.name)",
            "Semantic index: \(context.semanticIndex.entries.count) entries, strategy: \(self.context.configuration.reasoning.semanticMatching.name)",
            "Encoded schema: \(structuralEncoding.encodeKeyPaths(context).utf8.count) UTF-8 bytes",
            "Encoded document (\(structuralEncoding.includeDocumentInInstructions ? "requested by encoding" : "not requested by encoding")): \(structuralEncoding.encodeDocument(context).utf8.count) UTF-8 bytes",
        ]
    }
    private(set) var frameworkTranscript: String?
    var canSubmit: Bool { isActive && !isResponding && !isPersisting && pendingProposal == nil && hasDocument && availabilityState == .ready }
    var canApprove: Bool { isActive && transaction.canApprove }
    var hasDocument: Bool { snapshot() != nil }
    var feedbackRevision: Int { snapshot()?.revision ?? -1 }

    private let context: SBJAIContext<Root>
    private let guidedReasoning: (any SBJAIGuidedReasoning)?
    private(set) var guidedConversation = SBJAIGuidedConversation()
    private var guidedConversationDocumentID: String?

    private func resetGuidedConversation() {
        guidedConversation = .init()
        guidedConversationDocumentID = nil
    }

    private func bindGuidedConversation(to documentID: String?) {
        guard guidedReasoning != nil, guidedConversationDocumentID != documentID else { return }
        resetGuidedConversation()
        guidedConversationDocumentID = documentID
    }

    private func finishGuidedProposal(_ status: SBJAIGuidedConversation.Turn.Status) {
        guard guidedReasoning != nil else { return }
        let current = snapshot()
        guidedConversation.finishProposal(id: currentTurnID, status: status,
            revision: current?.id == guidedConversationDocumentID ? current?.revision : nil)
    }
    private var snapshot: @MainActor () -> SBJAssistantDocument<Root>? { context.snapshot }
    private var diagnostic: (@MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void)? { context.callbacks.diagnostic }
    var instructions: String { context.instructions(allowsMutation: snapshot().map { allowsMutation(for: $0) } ?? false).base }
    private var tokenDiagnostics: [String] = []
    private var domainInstructions: String { context.configuration.domainInstructions }
    private var backend: any SBJAIBackend { context.backend }
    private var registeredToolNames: [String] = []
    private var toolTrace: SBJAIToolTrace?
    private var executionDiagnostics: [String] = []
    @ObservationIgnored private var activeGuidedTrace: SBJAIGuidedRequestTrace?
    private(set) var evaluationToolCalls: [SBJAIEvaluationToolCall] = []
    private(set) var evaluationMetrics = SBJAIEvaluationTurnMetrics()
    private var evaluationContextMode: SBJAIEvaluationContextMode = .automatic

    func configureEvaluationContext(_ mode: SBJAIEvaluationContextMode) -> Bool {
        guard !isActive, !isResponding, session == nil, preparationTask == nil else { return false }
        if context.configuration.reasoning.strategy.usesGuidedReasoning {
            // Native session schema overrides are not guided projection controls.
            if case .automatic = mode { return true }
            return false
        }
        evaluationContextMode = mode
        return true
    }
    private var activeTraceAttempt: (trace: SBJAIToolTrace, offset: Int, attempt: Int)?
    private var structuralEncoding: any SBJStructuralEncoding { context.configuration.structure.encoding }
    private var traversalOptions: SBJTraversalOptions { context.configuration.structure.traversalOptions }
    private var session: (any SBJAISession)?
    private var preparationTask: Task<Void, Error>?
    private var preparationID: UUID?
    private var didPrepareModel: Bool
    private(set) var sessionInstructions: String?
    private var completedTranscript: (any SBJAIHistory)?
    private var activeRequest: Task<Void, Never>?
    private var generation = 0
    // A native tool may suspend while the presentation reviews a proposal.
    // Scope the waiter and tool adapters to this request/session, not the model's text.
    @ObservationIgnored private var mutationWaiter: (id: UUID, continuation: CheckedContinuation<String, any Error>)?
    private var mutationAttempted = false
    private var mutationCommittedVersion: DocumentVersion?
    private var sessionToolID: UUID?
    private struct DocumentVersion: Equatable, Sendable {
        let id: String
        let revision: Int
        let allowsEditing: Bool
        init(_ document: SBJAssistantDocument<Root>) {
            id = document.id
            revision = document.revision
            allowsEditing = document.allowsEditing
        }
    }
    private var sessionDocument: DocumentVersion?

    init(context: SBJAIContext<Root>) {
        self.context = context
        self.guidedReasoning = context.configuration.reasoning.strategy.resolve(using: context.backend)
        self.didPrepareModel = context.modelIsPrepared
        self.supportsMutation = context.persist != nil && Root.self is any SBJMutableStructure.Type
        self.transaction = SBJAssistantTransaction(snapshot: context.snapshot, persist: context.persist)
    }

    func displayError(_ message: String) -> String { context.callbacks.displayError(message) }

    func activate() {
        guard !isActive else { return }
        isActive = true
        resetGuidedConversation()
        completedTranscript = nil
        messages = []
        frameworkTranscript = nil
        prewarm()
    }

    func startNewSession() {
        guard isActive else { return }
        invalidateRequest()
        clearDocumentContext()
        resetGuidedConversation()
        messages.removeAll()
        currentTurnID = UUID()
        feedback.deleteAll()
        prewarm()
    }

    func deactivate() {
        guard isActive || session != nil || structureContext != nil else { return }
        invalidateRequest()
        isActive = false
        clearDocumentContext()
        resetGuidedConversation()
    }

    /// Native tools capture an immutable snapshot for one document version.
    /// A different document/revision requires a new snapshot and session.
    func synchronize() {
        guard !isPersisting else { return }
        if transaction.synchronize() {
            finishGuidedProposal(.discarded)
            let documentChanged = sessionDocument?.id != snapshot()?.id
            invalidateRequest()
            clearDocumentContext()
            if documentChanged {
                messages = []
                bindGuidedConversation(to: snapshot()?.id)
            }
            else { messages.append(.init(speaker: .error, text: "The document changed. Please request the edit again.")) }
            return
        }
        // History is scoped independently of a prepared snapshot, which is
        // cleared after an approved mutation or a same-document revision.
        if guidedReasoning != nil, let historicalID = guidedConversationDocumentID,
           historicalID != snapshot()?.id {
            bindGuidedConversation(to: snapshot()?.id)
            messages = []
        }
        guard let previous = sessionDocument else { return }
        let current = snapshot().map(DocumentVersion.init)
        guard current != previous else { return }
        // The approved write is the only allowed version transition during a turn.
        if isResponding, let committed = mutationCommittedVersion, current == committed { return }
        let wasResponding = isResponding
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
        return try transaction.stage(document: document, location: location, replacement: replacement, options: traversalOptions, encoding: structuralEncoding)
    }

    /// Stage one checked edit and suspend the native tool until the user has
    /// reviewed it and (if approved) the host has confirmed persistence.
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
        let id = UUID()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                do {
                    _ = try stageMutation(document: document, location: proposal.location,
                                          replacement: proposal.replacement)
                    mutationAttempted = true
                    mutationWaiter = (id, continuation)
                } catch { continuation.resume(throwing: error) }
            }
        } onCancel: { [weak self] in
            Task { @MainActor in self?.cancelMutationWaiter(id: id) }
        }
    }

    private func finishMutation(_ result: Result<String, any Error>) {
        guard let waiter = mutationWaiter else { return }
        mutationWaiter = nil
        waiter.continuation.resume(with: result)
    }

    private func cancelMutationWaiter(id: UUID) {
        guard mutationWaiter?.id == id else { return }
        transaction.discardPending()
        finishMutation(.failure(CancellationError()))
    }

    func approve() {
        guard canApprove, pendingProposal != nil else { return }
        let request = generation
        let documentID = snapshot()?.id
        transaction.approve { [weak self] outcome in
            guard let self, self.isActive, self.generation == request else { return }
            guard self.snapshot()?.id == documentID else {
                self.finishMutation(.failure(SBJAssistantTransaction<Root>.Failure.staleProposal))
                return
            }
            switch outcome {
            case .applied:
                self.mutationCommittedVersion = self.snapshot().map(DocumentVersion.init)
                self.finishGuidedProposal(.applied)
                self.emit("proposal.applied")
                self.messages.append(.init(speaker: .assistant, text: "Changes applied."))
                self.finishMutation(.success(SBJAINativeToolGuidance.mutationApplied))
                if !self.isResponding { self.clearDocumentContext() }
            case .failed(let error):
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
        finishGuidedProposal(.rejected)
        emit("proposal.rejected")
        messages.append(.init(speaker: .assistant, text: "Proposed changes cancelled."))
        finishMutation(.success(SBJAINativeToolGuidance.mutationRejected))
    }

    /// Prepare the exact session that will handle the next request. Safe before
    /// activation and during a conversation; unavailable, busy, or already-created
    /// sessions are left alone. This is a best-effort hint, not a readiness guarantee.
    func prewarm() {
        guard availabilityState == .ready, !isResponding, !isPersisting, pendingProposal == nil else { return }
        synchronize()
        guard let source = snapshot(), availabilityState.canPrewarm(
            hasSession: session != nil || (guidedReasoning != nil && sessionInstructions != nil), isResponding: isResponding
        ) else { return }
        // The actual session is created only after the native tokenizer has
        // selected a structural representation that leaves space for inference.
        do { _ = try startPreparation(for: source.detached()) }
        catch { executionDiagnostics.append(error.localizedDescription) }
    }

    private func startPreparation(for document: SBJAssistantDocument<Root>) throws -> Task<Void, Error>? {
        let version = DocumentVersion(document)
        bindGuidedConversation(to: version.id)
        if sessionDocument != version {
            clearDocumentContext()
            structureContext = try SBJSemanticReadSnapshot(instance: document.content, traversalOptions: traversalOptions)
            sessionDocument = version
        }
        if session != nil { return nil }
        if let preparationTask { return preparationTask }
        guard let context = structureContext else { throw SBJSemanticReadError.noDocument }
        if guidedReasoning != nil { return startGuidedPreparation(for: document, snapshot: context, version: version) }
        let toolID = UUID()
        sessionToolID = toolID
        let tools = sessionTools(context, document: document, id: toolID)
        if let sessionInstructions {
            installSession(tools: tools, text: sessionInstructions)
            return nil
        }
        let id = UUID()
        preparationID = id
        let task = Task<Void, Error> { @MainActor [weak self] in
            guard let self else { throw CancellationError() }
            defer {
                if self.preparationID == id {
                    self.preparationTask = nil
                    self.preparationID = nil
                }
            }
            let preparationStarted = ContinuousClock.now
            if !self.didPrepareModel {
                try await self.backend.prepare()
                self.didPrepareModel = true
            }
            let modelDuration = preparationStarted.duration(to: .now)
            let semanticStarted = ContinuousClock.now
            do { try await self.context.configuration.reasoning.semanticMatching.prepare() }
            catch is CancellationError { throw CancellationError() }
            catch { try Task.checkCancellation() } // Search can still use lexical matching.
            let semanticDuration = semanticStarted.duration(to: .now)
            let preflightStarted = ContinuousClock.now
            let selected = try await self.prepareInstructions(context, tools: tools, allowsMutation: self.allowsMutation(for: document))
            try Task.checkCancellation()
            guard self.preparationID == id, self.sessionDocument == version,
                  self.snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
            self.sessionInstructions = selected.text
            self.tokenDiagnostics = selected.diagnostics + [
                "Session model preparation/check duration: \(modelDuration)",
                "Semantic matching preparation: \(self.context.configuration.reasoning.semanticMatching.name), \(semanticDuration)",
                "Session token preflight duration: \(preflightStarted.duration(to: .now))"
            ]
            self.installSession(tools: tools, text: selected.text)
        }
        preparationTask = task
        return task
    }

    private func startGuidedPreparation(for document: SBJAssistantDocument<Root>, snapshot: SBJSemanticReadSnapshot,
                                        version: DocumentVersion) -> Task<Void, Error>? {
        if sessionInstructions != nil { return nil }
        let id = UUID()
        preparationID = id
        let task = Task<Void, Error> { @MainActor [weak self] in
            guard let self else { throw CancellationError() }
            defer {
                if self.preparationID == id {
                    self.preparationTask = nil
                    self.preparationID = nil
                }
            }
            if !self.didPrepareModel {
                try await self.backend.prepare()
                try Task.checkCancellation()
                self.didPrepareModel = true
            }
            do { try await self.context.configuration.reasoning.semanticMatching.prepare() }
            catch is CancellationError { throw CancellationError() }
            catch { try Task.checkCancellation() }
            try Task.checkCancellation()
            guard self.preparationID == id, self.sessionDocument == version,
                  self.snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
            // Preview only: each guided inference constructs its own bounded projection.
            self.sessionInstructions = SBJAIInterpretationRequest(expression: "", domain: self.domainInstructions,
                allowsMutation: self.allowsMutation(for: document), index: snapshot.guidedSemanticIndex,
                candidates: [], declarationLimit: 100).instructions
            self.tokenDiagnostics = ["Reasoning strategy: guided (bounded semantic conversation; no native session)."]
        }
        preparationTask = task
        return task
    }

    private func allowsMutation(for document: SBJAssistantDocument<Root>) -> Bool {
        supportsMutation && document.allowsEditing
    }

    func sessionTools(_ context: SBJSemanticReadSnapshot, document: SBJAssistantDocument<Root>, id: UUID) -> any SBJAISessionTools {
        let version = DocumentVersion(document)
        let current: @MainActor @Sendable () -> Bool = { [weak self] in
            guard let self else { return false }
            return self.sessionToolID == id && self.isActive && self.isResponding && !self.mutationAttempted &&
                self.snapshot().map(DocumentVersion.init) == version
        }
        let trace = SBJAIToolTrace()
        toolTrace = trace
        let encoding = structuralEncoding
        let leaf: (@MainActor @Sendable ([String], String) async throws -> String)?
        let collection: (@MainActor @Sendable (SBJCollectionMutationRequest) async throws -> String)?
        if allowsMutation(for: document) {
            leaf = { [weak self] path, value in
                guard let self, current(), !Task.isCancelled else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                return try await self.requestLeafMutation(document: document, context: context, path: path, value: value)
            }
            collection = { [weak self] request in
                guard let self, current(), !Task.isCancelled else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                return try await self.requestCollectionMutation(document: document, context: context, request: request)
            }
        } else {
            leaf = nil
            collection = nil
        }
        return backend.makeTools(.init(snapshot: context, semanticMatching: self.context.configuration.reasoning.semanticMatching, isCurrent: current, structuralEncoding: encoding,
                                       trace: trace, leafMutation: leaf, collectionMutation: collection))
    }

    private func installSession(tools: any SBJAISessionTools, text: String) {
        registeredToolNames = tools.descriptors.map(\.name)
        let next = tools.makeSession(instructions: text, history: completedTranscript)
        session = next
        recordNativeToolDiagnostics(next.history, expected: registeredToolNames)
        tokenDiagnostics.removeAll { $0.hasPrefix("Native tool definition:") }
        tokenDiagnostics += next.history.toolDefinitionDiagnostics
        let started = ContinuousClock.now
        next.prewarm()
        tokenDiagnostics.removeAll { $0.hasPrefix("Native prewarm hint duration:") }
        tokenDiagnostics.append("Native prewarm hint duration: \(started.duration(to: .now))")
    }

    private func recordNativeToolDiagnostics(_ transcript: any SBJAIHistory, expected: [String]) {
        let native = transcript.toolNames
        tokenDiagnostics.removeAll { $0.hasPrefix("Native transcript tools:") || $0.hasPrefix("Tool registration mismatch:") }
        tokenDiagnostics.append("Native transcript tools: " + (native.isEmpty ? "(none reported)" : native.joined(separator: ", ")))
        if Set(expected) != Set(native) {
            tokenDiagnostics.append("Tool registration mismatch: expected " + expected.joined(separator: ", "))
        }
    }

    private func conversationSession(for document: SBJAssistantDocument<Root>) async throws -> any SBJAISession {
        let preparation = try startPreparation(for: document)
        try await preparation?.value
        try Task.checkCancellation()
        guard sessionDocument == DocumentVersion(document), let session else { throw CancellationError() }
        return session
    }

    var canPrintInstructions: Bool { hasDocument && !isResponding }

    /// Inspect the exact candidate instructions, even before native session installation.
    /// Local conversation diagnostic only; do not send to the model or feedback collector.
    func printInstructions() {
        guard canPrintInstructions, let source = snapshot() else { return }
        do {
            let document = try source.detached()
            let context: SBJSemanticReadSnapshot
            if sessionDocument == DocumentVersion(document), let existing = structureContext {
                context = existing
            } else {
                context = try SBJSemanticReadSnapshot(instance: document.content, traversalOptions: traversalOptions)
            }
            if guidedReasoning != nil {
                let preview = SBJAIInterpretationRequest(expression: "", domain: domainInstructions,
                    allowsMutation: allowsMutation(for: document), index: context.guidedSemanticIndex,
                    candidates: [], declarationLimit: 100)
                messages.append(.init(speaker: .diagnostic, text: "Guided instruction preview (projection varies per request):\n" + preview.instructions))
                return
            }
            let text = sessionDocument == DocumentVersion(document) ? (sessionInstructions ?? self.context.instructions(allowsMutation: allowsMutation(for: document)).complete(snapshot: context)) : self.context.instructions(allowsMutation: allowsMutation(for: document)).complete(snapshot: context)
            messages.append(.init(speaker: .diagnostic, text: text))
        } catch {
            messages.append(.init(speaker: .diagnostic, text: error.localizedDescription))
        }
    }

    /// Measure the complete schema before prewarming. Never silently truncate it.
    private func prepareInstructions(_ context: SBJSemanticReadSnapshot, tools: any SBJAISessionTools, allowsMutation: Bool) async throws -> (text: String, diagnostics: [String]) {
        let composition = self.context.instructions(allowsMutation: allowsMutation)
        let full = composition.complete(snapshot: context)
        let toolTokens = try await optionalMetric { try await tools.tokenCount() }
        let fullTokens = try await optionalMetric { try await backend.instructionTokenCount(for: full) }
        let capacity = try await optionalMetric { try await backend.contextCapacity() }
        let baseTokens = try await optionalMetric { try await backend.instructionTokenCount(for: composition.base) }
        let appTokens = try await optionalMetric { try await backend.instructionTokenCount(for: domainInstructions) }
        let packageTokens = try await optionalMetric { try await backend.instructionTokenCount(for: composition.package) }
        let structure = structuralEncoding.encodeKeyPaths(context)
        let structureTokens = try await optionalMetric { try await backend.instructionTokenCount(for: structure) }
        var diagnostics = [
            "Static declarations: \(context.declarationCount)",
            "Expanded key paths: \(context.schemaEntries().count)",
            "Snapshot nodes: \(context.entries.count)",
            "Selected model: \(backend.providerName)",
            "Configured tools: \(tools.descriptors.map(\.name).joined(separator: ", "))"
        ]
        diagnostics += backend.capabilityDiagnostics
        for (index, tool) in tools.descriptors.enumerated() {
            let count = try await optionalMetric { try await tools.tokenCount(at: index) }
            diagnostics.append("Registered tool: \(tool.name)\nDescription: \(tool.description)\nIncludes schema in instructions: \(tool.includesSchemaInInstructions)\nStandalone token estimate: \(count.map { "\($0) tokens" } ?? "not reported")")
        }
        for (label, value) in [("Model context capacity", capacity), ("Application instructions", appTokens),
            ("Package instructions", packageTokens), ("Encoded schema", structureTokens),
            ("Base instructions", baseTokens), ("Complete structural instructions", fullTokens),
            ("Registered tools (include argument schemas)", toolTokens)] {
            diagnostics.append("\(label): \(value.map { "\($0) tokens" } ?? "not reported")")
        }
        try Task.checkCancellation()
        switch evaluationContextMode {
        case .automatic: break
        case .complete:
            return (full, diagnostics + ["Structure delivery: evaluation forced complete schema."])
        case .outline(let rootLimit):
            let limit = max(0, rootLimit)
            let reduced = composition.reduced(snapshot: context, rootLimit: limit)
            return (reduced, diagnostics + ["Structure delivery: evaluation forced outline (up to \(limit) root paths)."])
        }
        if let fullTokens, let toolTokens, let capacity {
            let total = fullTokens + toolTokens
            diagnostics.append("Initial context component sum (estimate): \(total) tokens")
            diagnostics.append("Estimated remaining context: \(capacity - total) tokens")
            if !SBJAIAdaptiveContext.fits(instructions: fullTokens, tools: toolTokens, capacity: capacity) {
                // Preserve the entire domain, while reducing only structural context.
                // The root browser remains available even when no outline fits.
                for limit in [24, 12, 6, 0] {
                    let reduced = composition.reduced(snapshot: context, rootLimit: limit)
                    guard let measured = try await optionalMetric({ try await backend.instructionTokenCount(for: reduced) }) else { continue }
                    if SBJAIAdaptiveContext.fits(instructions: measured, tools: toolTokens, capacity: capacity) {
                        diagnostics.append("Structure delivery: adaptive outline (up to \(limit) root paths); \(measured) instruction tokens; full domain retained.")
                        diagnostics.append("Estimated remaining context after adaptation: \(capacity - measured - toolTokens) tokens")
                        return (reduced, diagnostics)
                    }
                }
                // If even the minimum context cannot leave the preferred reserve,
                // accept it only when there is still some generation space.
                let minimal = composition.reduced(snapshot: context, rootLimit: 0)
                if let measured = try await optionalMetric({ try await backend.instructionTokenCount(for: minimal) }),
                   toolTokens < capacity, measured < capacity - toolTokens {
                    diagnostics.append("Structure delivery: root discovery only; limited generation headroom.")
                    return (minimal, diagnostics)
                }
                // A tiny provider may fit the complete schema but not the longer
                // discovery policy. Preserve the complete schema in that case.
                if total < capacity { return (full, diagnostics + ["Structure delivery: full, limited generation headroom."]) }
                tokenDiagnostics = diagnostics
                throw StructuralContextError.structureTooLarge(tokens: total, capacity: capacity)
            }
        } else {
            diagnostics.append("Context preflight incomplete; relying on provider limits and session recovery.")
        }
        return (full, diagnostics + ["Structure delivery: \(structuralEncoding.name)"])
    }

    private func optionalMetric(_ read: () async throws -> Int?) async throws -> Int? {
        do { return try await read() }
        catch is CancellationError { throw CancellationError() }
        catch { return nil }
    }

    private enum StructuralContextError: LocalizedError {
        case structureTooLarge(tokens: Int, capacity: Int)
        case mutationTurnExceeded
        var errorDescription: String? {
            switch self {
            case .mutationTurnExceeded: "The model ran out of context after a mutation request. The review outcome is shown in the conversation; the request was not replayed."
            case .structureTooLarge(let tokens, let capacity):
                "The complete structural instructions and registered tools require approximately \(tokens) tokens; model context capacity is \(capacity). Even adaptive structural discovery could not fit the domain and tools."
            }
        }
    }

    func submit(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Do not accept a new request while a prior native request is active.
        guard !isResponding else { return }
        synchronize()
        guard canSubmit, !question.isEmpty, let source = snapshot() else { return }
        let document: SBJAssistantDocument<Root>
        do { document = try source.detached() }
        catch { messages.append(.init(speaker: .error, text: error.localizedDescription)); return }
        let version = DocumentVersion(document)
        mutationAttempted = false
        mutationCommittedVersion = nil
        generation += 1
        let request = generation
        currentTurnID = UUID()
        executionDiagnostics = []
        let guidedTrace = guidedReasoning == nil ? nil : SBJAIGuidedRequestTrace()
        activeGuidedTrace = guidedTrace
        evaluationToolCalls = []
        evaluationMetrics = .init()
        isResponding = true
        messages.append(.init(speaker: .user, text: question))
        activeRequest = Task { [weak self] in
            guard let self, self.generation == request, !Task.isCancelled else { return }
            let started = ContinuousClock.now
            var failedTranscript: String?
            var latestSession: (any SBJAISession)?
            var retainGuidedProposal = false
            defer {
                if self.generation == request {
                    if !retainGuidedProposal { self.transaction.discardPending() }
                    self.finishMutation(.failure(CancellationError()))
                    self.isResponding = false
                    self.activeRequest = nil
                    let latest = latestSession.map { $0.history.diagnosticText } ?? self.completedTranscript.map { $0.diagnosticText }
                    let transcripts = [failedTranscript.map { "Before recovery:\n" + $0 }, latest.map { failedTranscript == nil ? $0 : "After recovery:\n" + $0 }].compactMap { $0 }
                    // A committed mutation must never leave a session backed by the old snapshot.
                    if self.mutationCommittedVersion != nil {
                        let trace = self.executionDiagnostics
                        self.clearDocumentContext()
                        self.executionDiagnostics = trace
                    }
                    self.mutationCommittedVersion = nil
                    // Do not publish a previous document's trace after a version change.
                    if let guidedTrace, self.snapshot().map(DocumentVersion.init) == version {
                        self.executionDiagnostics += guidedTrace.lines
                    }
                    self.activeGuidedTrace = nil
                    self.frameworkTranscript = transcripts.isEmpty ? nil : transcripts.joined(separator: "\n\n")
                    self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request duration:") }
                    self.tokenDiagnostics.append("Latest request duration: \(started.duration(to: .now))")
                }
            }
            do {
                // The host may change documents before this task starts. Never
                // build or answer against a stale captured document version.
                guard self.snapshot().map(DocumentVersion.init) == version else {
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
                self.tokenDiagnostics.removeAll {
                    $0.hasPrefix("Latest user question:") || $0.hasPrefix("Latest submitted prompt:") || $0.hasPrefix("Latest retry prompt:") || $0.hasPrefix("Latest input language:") || $0.hasPrefix("Latest automatic retrieval:")
                }
                if let questionTokens = try? await self.backend.tokenCount(for: question) {
                    guard self.generation == request, !Task.isCancelled else { return }
                    self.evaluationMetrics.questionTokens = questionTokens
                    self.tokenDiagnostics.append("Latest user question: \(questionTokens) tokens")
                }
                let prompt = try await self.augmentedPrompt(question)
                if let promptTokens = try await self.optionalMetric({ try await self.backend.tokenCount(for: prompt) }) {
                    guard self.generation == request, !Task.isCancelled else { return }
                    self.evaluationMetrics.promptTokens = promptTokens
                    self.tokenDiagnostics.append("Latest submitted prompt: \(promptTokens) tokens")
                }
                guard self.generation == request, !Task.isCancelled else { return }
                guard self.snapshot().map(DocumentVersion.init) == version else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed before the query. Ask again."))
                    return
                }
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request error:") || $0.hasPrefix("Latest turn tool diagnostics:") || $0.hasPrefix("Latest response tool markup:") || $0.hasPrefix("Native transcript may omit") }
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest inference attempt ") || $0.hasPrefix("Context recovery:") }
                let response: String
                do {
                    response = try await self.respond(session, prompt: prompt, attempt: 1, request: request)
                } catch {
                    guard self.backend.contextLimit(for: error) != nil else { throw error }
                    // Never replay a turn that has already staged a mutation.
                    if self.mutationAttempted { throw StructuralContextError.mutationTurnExceeded }
                    guard self.generation == request, !Task.isCancelled else { return }
                    guard self.snapshot().map(DocumentVersion.init) == version else {
                        self.discardStaleDocument(version)
                        self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
                        return
                    }
                    failedTranscript = session.history.diagnosticText
                    // Only the last successful transcript is eligible for replay.
                    // The failed prompt and its partial tool activity are excluded.
                    let previous = self.completedTranscript ?? session.initialHistory
                    if let condensed = previous.recoveryHistory() {
                        self.tokenDiagnostics.append("Context recovery: reduced retained conversation from \(previous.entryCount) to \(condensed.entryCount) entries.")
                        self.completedTranscript = condensed
                    } else if self.completedTranscript == nil, let context = self.structureContext {
                        // On the first turn there is no conversation to preserve.
                        // A provider transcript otherwise retains its original instructions.
                        let minimal = self.context.instructions(allowsMutation: self.allowsMutation(for: document)).reduced(snapshot: context, rootLimit: 0)
                        guard self.sessionInstructions != minimal || prompt != question else {
                            self.tokenDiagnostics.append("Context recovery: skipped; already minimal with no completed turns.")
                            failedTranscript = nil
                            throw error
                        }
                        self.sessionInstructions = minimal
                        self.tokenDiagnostics.append("Context recovery: fresh session with root discovery only; domain retained.")
                    } else {
                        self.tokenDiagnostics.append("Context recovery: skipped; no completed turns to remove.")
                        failedTranscript = nil
                        throw error
                    }
                    self.session = nil
                    latestSession = nil
                    session = try await self.conversationSession(for: document)
                    latestSession = session
                    self.emit("session.rollover")
                    if let retryTokens = try? await self.backend.tokenCount(for: question) {
                        guard self.generation == request, !Task.isCancelled else { return }
                        self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest retry prompt:") }
                        self.evaluationMetrics.retryPromptTokens = retryTokens
                        self.tokenDiagnostics.append("Latest retry prompt: \(retryTokens) tokens")
                    }
                    // Exactly one retry. A second context error reaches the outer catch.
                    response = try await self.respond(session, prompt: question, attempt: 2, request: request)
                }
                guard self.generation == request, !Task.isCancelled else { return }
                guard self.snapshot().map(DocumentVersion.init) == (self.mutationCommittedVersion ?? version) else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
                    return
                }
                self.completedTranscript = session.history
                self.recordNativeToolDiagnostics(session.history, expected: self.registeredToolNames)
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest turn tool diagnostics:") || $0.hasPrefix("Latest response tool markup:") || $0.hasPrefix("Native transcript may omit") }
                self.tokenDiagnostics += session.history.turnDiagnostics(response: response)
                self.messages.append(.init(speaker: .assistant, text: response))
            } catch {
                guard self.generation == request, !Task.isCancelled else { return }
                self.session = nil
                if let latestSession {
                    self.recordNativeToolDiagnostics(latestSession.history, expected: self.registeredToolNames)
                    self.tokenDiagnostics.append("Native transcript may omit the failed turn; use the direct execution trace for actual invocations.")
                }
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request error:") }
                self.tokenDiagnostics.append("Latest request error: \(String(reflecting: error))")
                if self.snapshot().map(DocumentVersion.init) != (self.mutationCommittedVersion ?? version) {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again."))
                } else {
                    self.emit("request.failed")
                    if error is SBJAIGuidedDeadline.Expired {
                        self.evaluationMetrics.guidedDeadlineExpired = true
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
                               version: DocumentVersion, request: Int,
                               strategy: any SBJAIGuidedReasoning) async throws -> Bool {
        let deadline = ContinuousClock.now.advanced(by: .seconds(60))
        return try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
            let preparation = try startPreparation(for: document)
            try await preparation?.value
            try SBJAIGuidedDeadline.check()
            guard generation == request, snapshot().map(DocumentVersion.init) == version,
                  let structure = structureContext else { throw CancellationError() }
            let started = ContinuousClock.now
            let memberIndex = try await SBJAIRuntimeMemberIndex.build(snapshot: structure)
            let matchedMembers = Array(memberIndex.matches(question).prefix(24))
            let historyMatches = memberIndex.history(conversation: guidedConversation, snapshot: structure).matches
            let addresses = memberIndex.addresses(matches: matchedMembers + historyMatches, index: structure.guidedSemanticIndex)
            SBJAIGuidedRequestTrace.record("Unified semantic retrieval: \(structure.guidedSemanticIndex.entries.count) templates, \(addresses.count) realized addresses.")
            let candidates: [SBJAISemanticIndex.Candidate]
            do {
                let result = try await structure.guidedSemanticIndex.search(question, limit: 8, strategy: context.configuration.reasoning.semanticMatching, addresses: addresses)
                candidates = result.candidates
                SBJAIGuidedRequestTrace.record("Initial retrieval: \(result.strategy), top 8 requested.")
            } catch is CancellationError { throw CancellationError() }
            catch {
                SBJAIGuidedRequestTrace.record("Initial retrieval failed; lexical fallback: \(String(describing: error))")
                let result = try await structure.guidedSemanticIndex.search(question, limit: 8, strategy: SBJAILexicalSemanticMatching(), addresses: addresses)
                candidates = result.candidates
                SBJAIGuidedRequestTrace.record("Fallback retrieval: \(result.strategy), top 8 requested.")
            }
            try SBJAIGuidedDeadline.check()
            guard generation == request, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
            evaluationMetrics.retrievalSeconds = SBJAIEvaluation.seconds(started.duration(to: .now))
            evaluationMetrics.retrievalCandidates = candidates
            let writable = allowsMutation(for: document)
            SBJAIGuidedRequestTrace.record("Editing authority: allowed=\(writable); documentAllowsEditing=\(document.allowsEditing); persistenceConfigured=\(context.persist != nil); mutableRoot=\(Root.self is any SBJMutableStructure.Type).")
            let stage: (@MainActor ([String], String) throws -> SBJStructuralChangeSummary)?
            if writable {
                stage = { [self] path, value in
                    try SBJAIGuidedDeadline.check()
                    guard generation == request, isActive, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
                    let proposal = try SBJLeafMutation.prepare(document.content, snapshot: structure, keyPath: path, value: value)
                    return try stageMutation(document: document, location: proposal.location, replacement: proposal.replacement)
                }
            } else { stage = nil }
            let authorization = context.configuration.reasoning.methodAuthorization
            var methodIntents: [[String]: [SBJAIMethodIntent]] = [:]
            for entry in structure.guidedSemanticIndex.entries where entry.kind == "method" {
                guard let method = structure.guidedSemanticIndex.method(for: entry.path) else { continue }
                methodIntents[entry.path] = SBJAIMethodIntent.allCases.filter {
                    SBJAIMethodSemantics.compatible(method, intent: $0, allowsMutation: writable) && authorization(method, $0)
                }
            }
            SBJAIGuidedRequestTrace.record("Semantic methods: \(structure.guidedSemanticIndex.methodCount); with authorized execution modes: \(methodIntents.values.filter { !$0.isEmpty }.count).")
            let execution = SBJAIGuidedExecution(snapshot: structure, strategy: strategy, matching: context.configuration.reasoning.semanticMatching,
                encoding: structuralEncoding, isCurrent: { [self] in
                    generation == request && isActive && !Task.isCancelled && snapshot().map(DocumentVersion.init) == version
                }, stageMutation: stage, methodIntents: methodIntents, executeMethod: { [self] path, decision, intent in
                    try SBJAIGuidedDeadline.check()
                    guard generation == request, isActive, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
                    return try SBJAIMethodExecution.invoke(root: document.content, snapshot: structure, decision: decision,
                        resolvedPath: path, intent: intent, allowsMutation: writable, authorization: authorization,
                        encoding: structuralEncoding, isolation: document.isolation) { candidate, changes in
                            guard generation == request, isActive, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
                            _ = try transaction.stageCandidate(document: document, candidate: candidate, changes: changes)
                        }
                }, maxAttempts: 3)
            let conversation = guidedConversation
            let executionStarted = ContinuousClock.now
            let outcome = try await execution.run(expression: question, domain: domainInstructions, allowsMutation: writable, candidates: candidates, conversation: conversation, memberIndex: memberIndex)
            try SBJAIGuidedDeadline.check()
            guard generation == request, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
            executionDiagnostics += outcome.attempts.enumerated().map { index, attempt in
                "Guided attempt \(index + 1): \(attempt.decision.map { "\($0.action.rawValue) \($0.path)" } ?? "no decision"); \(attempt.feedback)"
            }
            executionDiagnostics.append("Guided outcome: \(outcome.status.rawValue)")
            if let evidence = outcome.evidencePresentation { executionDiagnostics.append(evidence) }
            executionDiagnostics.append("Guided historical context: \(conversation.turns.count) retained turns, \(conversation.omittedTurns) omitted, \(conversation.promptData.utf8.count) UTF-8 bytes.")
            let executionSeconds = SBJAIEvaluation.seconds(executionStarted.duration(to: .now))
            @MainActor
            func observe(answer: String?, synthesisSeconds: Double?) {
                evaluationMetrics.guided = .init(status: outcome.status.rawValue,
                    decision: outcome.attempts.last?.decision, resolvedPath: outcome.path,
                    evidence: [.response, .denied].contains(outcome.status) ? "" : outcome.evidence, attempts: outcome.attempts.count, answer: answer,
                    executionSeconds: executionSeconds, synthesisSeconds: synthesisSeconds)
            }
            observe(answer: nil, synthesisSeconds: nil)
            @MainActor
            func record(_ status: SBJAIGuidedConversation.Turn.Status, answer: String) {
                guidedConversation.append(id: currentTurnID, revision: version.revision, expression: question,
                    decision: outcome.attempts.last?.decision, path: outcome.path, evidence: [.response, .denied].contains(status) ? "" : outcome.evidence,
                    answer: answer, status: status)
            }
            switch outcome.status {
            case .proposal:
                // The normal review UI owns approval. Keep the proposal after this turn
                // completes, and do not claim persistence or launch further inference.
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
                    guard generation == request, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
                    // Host-owned execution result is always visible. The separate
                    // generated explanation is not a receipt for a state change.
                    answer = synthesized
                    observe(answer: synthesized, synthesisSeconds: SBJAIEvaluation.seconds(synthesisStarted.duration(to: .now)))
                }
                try SBJAIGuidedDeadline.check()
                guard generation == request, snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
                let executionResult = outcome.directAnswer == nil ? "Read result (no changes applied): \(outcome.path.joined(separator: " / ")): \(outcome.evidence)" : nil
                messages.append(.init(speaker: .assistant, text: answer, evidence: outcome.evidencePresentation ?? outcome.evidence, executionResult: executionResult))
                record(.read, answer: answer)
            case .clarification:
                messages.append(.init(speaker: .assistant, text: outcome.evidence))
                observe(answer: outcome.evidence, synthesisSeconds: nil)
                record(.clarification, answer: outcome.evidence)
            case .response:
                let answer = outcome.evidence
                executionDiagnostics.append("Path-independent response; no document values read.")
                messages.append(.init(speaker: .assistant, text: answer))
                observe(answer: outcome.evidence, synthesisSeconds: nil)
                record(.response, answer: answer)
            case .denied:
                let answer = outcome.evidence
                executionDiagnostics.append("Execution authorization denied; no changes applied.")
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
        let request = generation
        let language = SBJAIAdaptiveContext.language(of: question)
        tokenDiagnostics.append("Latest input language: \(language ?? "undetermined")")
        guard let snapshot = structureContext, question.utf8.count <= 4096 else { return question }
        let retrievalStarted = ContinuousClock.now
        let members = try await SBJAIRuntimeMemberIndex.build(snapshot: snapshot)
        let addresses = members.addresses(matches: Array(members.matches(question).prefix(24)), index: snapshot.semanticIndex)
        let result: SBJAISemanticIndex.Result
        do { result = try await snapshot.semanticIndex.search(question, limit: 3, strategy: context.configuration.reasoning.semanticMatching, addresses: addresses) }
        catch is CancellationError { throw CancellationError() }
        catch { result = try await snapshot.semanticIndex.search(question, limit: 3, strategy: SBJAILexicalSemanticMatching(), addresses: addresses) }
        try Task.checkCancellation()
        guard generation == request else { throw CancellationError() }
        evaluationMetrics.retrievalSeconds = SBJAIEvaluation.seconds(retrievalStarted.duration(to: .now))
        evaluationMetrics.retrievalCandidates = result.candidates
        evaluationMetrics.suppliedCandidates = []
        // Suppress weak automatic matches; explicit findPaths is unrestricted.
        let candidates = result.candidates.filter { $0.score >= 0.55 }
        guard !candidates.isEmpty else {
            tokenDiagnostics.append("Latest automatic retrieval: no strong candidates.")
            return question
        }
        let capacity = try await optionalMetric { try await backend.contextCapacity() }
        let original = try await optionalMetric { try await backend.tokenCount(for: question) }
        for count in stride(from: candidates.count, through: 1, by: -1) {
            let selected = Array(candidates.prefix(count))
            let prompt = SBJAIAdaptiveContext.prompt(question: question, candidates: selected)
            guard prompt.utf8.count - question.utf8.count <= 1536 else { continue }
            if let capacity, let original,
               let tokens = try await optionalMetric({ try await backend.tokenCount(for: prompt) }),
               tokens - original > max(1, capacity / 16) { continue }
            try Task.checkCancellation()
            guard generation == request else { throw CancellationError() }
            evaluationMetrics.suppliedCandidates = selected
            tokenDiagnostics.append("Latest automatic retrieval: \(result.strategy), \(selected.map { "\($0.path) (\($0.score))" }.joined(separator: "; "))")
            return prompt
        }
        try Task.checkCancellation()
        guard generation == request else { throw CancellationError() }
        tokenDiagnostics.append("Latest automatic retrieval: omitted for prompt budget.")
        return question
    }

    private func respond(_ session: any SBJAISession, prompt: String, attempt: Int, request: Int) async throws -> String {
        let started = ContinuousClock.now
        let trace = toolTrace
        trace?.reset()
        if let trace { activeTraceAttempt = (trace, 0, attempt) }
        defer {
            if generation == request {
                if let trace {
                    executionDiagnostics += trace.diagnostics(from: 0, attempt: attempt)
                    evaluationToolCalls += trace.observations(attempt: attempt)
                }
                activeTraceAttempt = nil
                tokenDiagnostics.append("Latest inference attempt \(attempt) duration: \(started.duration(to: .now))")
            }
        }
        return try await session.respond(to: prompt)
    }

    private func discardStaleDocument(_ version: DocumentVersion) {
        if snapshot()?.id != version.id {
            messages = []
            bindGuidedConversation(to: snapshot()?.id)
        }
        clearDocumentContext()
    }

    private func clearDocumentContext() {
        session = nil
        sessionToolID = nil
        toolTrace = nil
        activeTraceAttempt = nil
        executionDiagnostics = []
        sessionDocument = nil
        preparationTask?.cancel()
        preparationTask = nil
        preparationID = nil
        structureContext = nil
        snapshotDiagnosticCache = nil
        sessionInstructions = nil
        tokenDiagnostics = []
        completedTranscript = nil
        frameworkTranscript = nil
    }

    private func invalidateRequest() {
        if pendingProposal != nil { finishGuidedProposal(.discarded) }
        transaction.discardPending()
        finishMutation(.failure(CancellationError()))
        mutationAttempted = false
        mutationCommittedVersion = nil
        sessionToolID = nil
        generation += 1
        activeRequest?.cancel()
        activeRequest = nil
        activeGuidedTrace = nil
        preparationTask?.cancel()
        preparationTask = nil
        preparationID = nil
        isResponding = false
        // A cancelled native session may still be unwinding. Never reuse it.
        session = nil
    }

    func stop() {
        guard isResponding || pendingProposal != nil else { return }
        let trace = activeTraceAttempt
        let guidedLines = activeGuidedTrace?.lines
        invalidateRequest()
        if let guidedLines {
            executionDiagnostics += guidedLines
            executionDiagnostics.append("Guided trace captured at stop; outstanding calls may still unwind.")
        }
        if let trace {
            executionDiagnostics += trace.trace.diagnostics(from: trace.offset, attempt: trace.attempt)
            evaluationToolCalls += trace.trace.observations(attempt: trace.attempt)
            executionDiagnostics.append("Tool trace captured at stop; outstanding calls may still unwind.")
        }
        activeTraceAttempt = nil
        emit("request.stopped")
        messages.append(.init(speaker: .assistant, text: "Request stopped."))
    }

    private func emit(_ code: String) {
        let event = SBJAssistantDiagnostic(code: code)
        feedback.record(event: event, turnID: currentTurnID, revision: feedbackRevision)
        diagnostic?(event, currentTurnID, feedbackRevision)
    }
}
