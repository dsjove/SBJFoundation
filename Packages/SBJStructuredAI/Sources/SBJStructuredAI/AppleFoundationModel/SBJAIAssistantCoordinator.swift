#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import Observation
import SBJStructure

/// Conversational boundary. Mutation transactions are independent of native tools.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
@Observable
final class SBJAIAssistantCoordinator<Root>: SBJAssistantCoordinating, SBJAssistantPresenting {
    var availabilityState: SBJAssistantState { model.assistantState(fallback: modelAvailability) }
    var availabilityProviderName: String? { model.assistantProviderName }
    func availabilityMessage(for state: SBJAssistantState) -> String? { model.assistantAvailabilityMessage(for: state) }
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
    var frameworkDiagnostics: [String] {
        guard let context = structureContext else { return executionDiagnostics }
        return [
            "Static structure: \(context.rootType), \(context.declarationCount) declarations, \(context.entries.count) snapshot nodes",
            "Structural encoding: \(structuralEncoding.name)",
            "Encoded schema: \(structuralEncoding.encodeKeyPaths(context).utf8.count) UTF-8 bytes",
            "Encoded document (\(structuralEncoding.includeDocumentInInstructions ? "included" : "not included") at session start): \(structuralEncoding.encodeDocument(context).utf8.count) UTF-8 bytes",
        ] + tokenDiagnostics + executionDiagnostics
    }
    private(set) var frameworkTranscript: String?
    var canSubmit: Bool { isActive && !isResponding && !isPersisting && pendingProposal == nil && hasDocument && availabilityState == .ready }
    var canApprove: Bool { isActive && transaction.canApprove }
    var hasDocument: Bool { snapshot() != nil }
    var feedbackRevision: Int { snapshot()?.revision ?? -1 }

    private let context: SBJAIContext<Root>
    private var snapshot: @MainActor () -> SBJAssistantDocument<Root>? { context.snapshot }
    private var diagnostic: (@MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void)? { context.diagnostic }
    var instructions: String { context.instructions(allowsMutation: snapshot().map { allowsMutation(for: $0) } ?? false).base }
    private var tokenDiagnostics: [String] = []
    private var domainInstructions: String { context.domainInstructions }
    private var model: any LanguageModel { context.model }
    private var modelAvailability: @MainActor () -> SBJAssistantState { context.modelAvailability }
    private var registeredToolNames: [String] = []
    private var toolTrace: SBJAIToolTrace?
    private var executionDiagnostics: [String] = []
    private var activeTraceAttempt: (trace: SBJAIToolTrace, offset: Int, attempt: Int)?
    private var structuralEncoding: any SBJStructuralEncoding { context.structuralEncoding }
    private var traversalOptions: SBJTraversalOptions { context.traversalOptions }
    private var session: LanguageModelSession?
    private var preparationTask: Task<Void, Error>?
    private var preparationID: UUID?
    private var didPrepareModel: Bool
    private(set) var sessionInstructions: String?
    private var completedTranscript: Transcript?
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
        self.didPrepareModel = context.modelIsPrepared
        self.supportsMutation = context.persist != nil && Root.self is any SBJMutableStructure.Type
        self.transaction = SBJAssistantTransaction(snapshot: context.snapshot, persist: context.persist)
    }

    func displayError(_ message: String) -> String { context.displayError(message) }

    func activate() {
        guard !isActive else { return }
        isActive = true
        completedTranscript = nil
        messages = []
        frameworkTranscript = nil
        prewarm()
    }

    func startNewSession() {
        guard isActive else { return }
        invalidateRequest()
        clearDocumentContext()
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
    }

    /// Native tools capture an immutable snapshot for one document version.
    /// A different document/revision requires a new snapshot and session.
    func synchronize() {
        guard !isPersisting else { return }
        if transaction.synchronize() {
            let documentChanged = sessionDocument?.id != snapshot()?.id
            invalidateRequest()
            clearDocumentContext()
            if documentChanged { messages = [] }
            else { messages.append(.init(speaker: .error, text: "The document changed. Please request the edit again.")) }
            return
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
    func stageMutation(document: SBJAssistantDocument<Root>, location: [String], replacement: Any,
                       changes: [SBJFieldChangeSummary]) throws -> SBJStructuralChangeSummary {
        guard isActive else { throw SBJAssistantTransaction<Root>.Failure.notWritable }
        return try transaction.stage(document: document, location: location, replacement: replacement, changes: changes)
    }

    /// Stage one checked edit and suspend the native tool until the user has
    /// reviewed it and (if approved) the host has confirmed persistence.
    func requestLeafMutation(document: SBJAssistantDocument<Root>, context: SBJSemanticReadSnapshot,
                             path: [String], value: String) async throws -> String {
        guard !mutationAttempted else { throw SBJLeafMutationError.resolution(SBJSemanticReadResult.error(SBJAINativeToolGuidance.duplicateMutation)) }
        let proposal = try SBJLeafMutation.prepare(document.model, snapshot: context, keyPath: path, value: value)
        return try await requestMutation(document: document, proposal: proposal)
    }

    func requestCollectionMutation(document: SBJAssistantDocument<Root>, context: SBJSemanticReadSnapshot,
                                   request: SBJCollectionMutationRequest) async throws -> String {
        guard !mutationAttempted else { throw SBJLeafMutationError.resolution(SBJSemanticReadResult.error(SBJAINativeToolGuidance.duplicateMutation)) }
        switch try SBJCollectionMutation.prepare(document.model, snapshot: context, request: request) {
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
                                          replacement: proposal.replacement, changes: [proposal.change])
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
                self.emit("proposal.applied")
                self.messages.append(.init(speaker: .assistant, text: "Changes applied."))
                self.finishMutation(.success(SBJAINativeToolGuidance.mutationApplied))
                if !self.isResponding { self.clearDocumentContext() }
            case .failed(let error):
                self.emit("proposal.approvalFailed")
                self.messages.append(.init(speaker: .error, text: error.localizedDescription))
                self.finishMutation(.failure(error))
            case .rejected: break
            }
        }
    }
    func reject() {
        guard isActive, transaction.reject() != nil else { return }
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
        guard let document = snapshot(), availabilityState.canPrewarm(
            hasSession: session != nil, isResponding: isResponding
        ) else { return }
        // The actual session is created only after the native tokenizer has
        // selected a structural representation that leaves space for inference.
        _ = try? startPreparation(for: document)
    }

    private func startPreparation(for document: SBJAssistantDocument<Root>) throws -> Task<Void, Error>? {
        let version = DocumentVersion(document)
        if sessionDocument != version {
            clearDocumentContext()
            structureContext = try SBJSemanticReadSnapshot(instance: document.model, traversalOptions: traversalOptions)
            sessionDocument = version
        }
        if session != nil { return nil }
        if let preparationTask { return preparationTask }
        guard let context = structureContext else { throw SBJSemanticReadError.noDocument }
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
                try await self.model.prepareAssistantModel()
                self.didPrepareModel = true
            }
            let modelDuration = preparationStarted.duration(to: .now)
            let preflightStarted = ContinuousClock.now
            let selected = try await self.prepareInstructions(context, tools: tools, allowsMutation: self.allowsMutation(for: document))
            try Task.checkCancellation()
            guard self.preparationID == id, self.sessionDocument == version,
                  self.snapshot().map(DocumentVersion.init) == version else { throw CancellationError() }
            self.sessionInstructions = selected.text
            self.tokenDiagnostics = selected.diagnostics + [
                "Session model preparation/check duration: \(modelDuration)",
                "Session token preflight duration: \(preflightStarted.duration(to: .now))"
            ]
            self.installSession(tools: tools, text: selected.text)
        }
        preparationTask = task
        return task
    }

    /// Inspect native definitions rather than parsing the transcript's debug text.
    static func nativeToolNames(in transcript: Transcript) -> [String] {
        for entry in transcript {
            if case .instructions(let instructions) = entry {
                return instructions.toolDefinitions.map(\.name)
            }
        }
        return []
    }

    private func allowsMutation(for document: SBJAssistantDocument<Root>) -> Bool {
        supportsMutation && document.allowsEditing
    }

    func sessionTools(_ context: SBJSemanticReadSnapshot, document: SBJAssistantDocument<Root>, id: UUID) -> [any Tool] {
        let version = DocumentVersion(document)
        let current: @MainActor @Sendable () -> Bool = { [weak self] in
            guard let self else { return false }
            return self.sessionToolID == id && self.isActive && self.isResponding && !self.mutationAttempted &&
                self.snapshot().map(DocumentVersion.init) == version
        }
        let trace = SBJAIToolTrace()
        toolTrace = trace
        let toolContext = self.context.toolContext(snapshot: context, isCurrent: current, trace: trace)
        var tools: [any Tool] = [
            SBJAIReadValueTool(context: toolContext),
            SBJAIReadKeysTool(context: toolContext),
            SBJAIReadDescriptionTool(context: toolContext),
            SBJAIReadCollectionStateTool(context: toolContext),
        ]
        if allowsMutation(for: document) {
            let leaf = SBJAIMutateValueTool(context: toolContext) { [weak self] path, value in
                guard let self, current(), !Task.isCancelled else { return toolContext.structuralEncoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                return try await self.requestLeafMutation(document: document, context: context, path: path, value: value)
            }
            let collection = SBJAIMutateCollectionTool(context: toolContext) { [weak self] request in
                guard let self, current(), !Task.isCancelled else { return toolContext.structuralEncoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                return try await self.requestCollectionMutation(document: document, context: context, request: request)
            }
            tools += [
                leaf,
                collection,
            ]
        }
        return tools
    }

    private func installSession(tools: [any Tool], text: String) {
        registeredToolNames = tools.map(\.name)
        let next = completedTranscript.map { LanguageModelSession(model: model, tools: tools, transcript: $0) }
            ?? LanguageModelSession(model: model, tools: tools, instructions: text)
        session = next
        recordNativeToolDiagnostics(next.transcript, expected: tools.map(\.name))
        tokenDiagnostics.removeAll { $0.hasPrefix("Native tool definition:") }
        for entry in next.transcript {
            if case .instructions(let instructions) = entry {
                for definition in instructions.toolDefinitions {
                    tokenDiagnostics.append("Native tool definition: \(definition.name)\nDescription: \(definition.description)\nArgument schema: \(String(reflecting: definition.parameters))")
                }
                break
            }
        }
        let started = ContinuousClock.now
        next.prewarm()
        tokenDiagnostics.removeAll { $0.hasPrefix("Native prewarm hint duration:") }
        tokenDiagnostics.append("Native prewarm hint duration: \(started.duration(to: .now))")
    }

    private func recordNativeToolDiagnostics(_ transcript: Transcript, expected: [String]) {
        let native = Self.nativeToolNames(in: transcript)
        tokenDiagnostics.removeAll { $0.hasPrefix("Native transcript tools:") || $0.hasPrefix("Tool registration mismatch:") }
        tokenDiagnostics.append("Native transcript tools: " + (native.isEmpty ? "(none reported)" : native.joined(separator: ", ")))
        if Set(expected) != Set(native) {
            tokenDiagnostics.append("Tool registration mismatch: expected " + expected.joined(separator: ", "))
        }
    }

    private func conversationSession(for document: SBJAssistantDocument<Root>) async throws -> LanguageModelSession {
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
        guard canPrintInstructions, let document = snapshot() else { return }
        do {
            let context: SBJSemanticReadSnapshot
            if sessionDocument == DocumentVersion(document), let existing = structureContext {
                context = existing
            } else {
                context = try SBJSemanticReadSnapshot(instance: document.model, traversalOptions: traversalOptions)
            }
            let text = self.context.instructions(allowsMutation: allowsMutation(for: document)).complete(snapshot: context)
            messages.append(.init(speaker: .diagnostic, text: text))
        } catch {
            messages.append(.init(speaker: .diagnostic, text: error.localizedDescription))
        }
    }

    /// Measure the complete schema before prewarming. Never silently truncate it.
    private func prepareInstructions(_ context: SBJSemanticReadSnapshot, tools: [any Tool], allowsMutation: Bool) async throws -> (text: String, diagnostics: [String]) {
        let composition = self.context.instructions(allowsMutation: allowsMutation)
        let full = composition.complete(snapshot: context)
        let toolTokens = try await optionalMetric { try await model.tokenCount(for: tools) }
        let fullTokens = try await optionalMetric { try await model.tokenCount(for: Instructions { full }) }
        let capacity = try await optionalMetric { try await model.contextCapacity() }
        let baseTokens = try await optionalMetric { try await model.tokenCount(for: Instructions { composition.base }) }
        let appTokens = try await optionalMetric { try await model.tokenCount(for: Instructions { domainInstructions }) }
        let packageTokens = try await optionalMetric { try await model.tokenCount(for: Instructions { composition.package }) }
        let structure = structuralEncoding.encodeKeyPaths(context)
        let structureTokens = try await optionalMetric { try await model.tokenCount(for: Instructions { structure }) }
        var diagnostics = [
            "Static declarations: \(context.declarationCount)",
            "Expanded key paths: \(context.schemaEntries().count)",
            "Snapshot nodes: \(context.entries.count)",
            "Selected model: \(model.assistantProviderName)",
            "Configured tools: \(tools.map(\.name).joined(separator: ", "))"
        ]
        diagnostics += model.assistantCapabilityDiagnostics
        for tool in tools {
            let count = try await optionalMetric { try await model.tokenCount(for: [tool]) }
            diagnostics.append("Registered tool: \(tool.name)\nDescription: \(tool.description)\nIncludes schema in instructions: \(tool.includesSchemaInInstructions)\nStandalone token estimate: \(count.map { "\($0) tokens" } ?? "not reported")")
        }
        for (label, value) in [("Model context capacity", capacity), ("Application instructions", appTokens),
            ("Package instructions", packageTokens), ("Encoded schema", structureTokens),
            ("Base instructions", baseTokens), ("Complete structural instructions", fullTokens),
            ("Registered tools (include argument schemas)", toolTokens)] {
            diagnostics.append("\(label): \(value.map { "\($0) tokens" } ?? "not reported")")
        }
        try Task.checkCancellation()
        if let fullTokens, let toolTokens, let capacity {
            let total = fullTokens + toolTokens
            diagnostics.append("Initial context component sum (estimate): \(total) tokens")
            diagnostics.append("Estimated remaining context: \(capacity - total) tokens")
            if total >= capacity {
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
                "The complete structural instructions and registered tools require approximately \(tokens) tokens; model context capacity is \(capacity). The structure was not truncated."
            }
        }
    }

    func submit(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Do not accept a new request while a prior native request is active.
        guard !isResponding else { return }
        synchronize()
        guard canSubmit, !question.isEmpty, let document = snapshot() else { return }
        let version = DocumentVersion(document)
        mutationAttempted = false
        mutationCommittedVersion = nil
        generation += 1
        let request = generation
        currentTurnID = UUID()
        executionDiagnostics = []
        isResponding = true
        messages.append(.init(speaker: .user, text: question))
        activeRequest = Task { [weak self] in
            guard let self, self.generation == request, !Task.isCancelled else { return }
            let started = ContinuousClock.now
            var failedTranscript: String?
            var latestSession: LanguageModelSession?
            defer {
                if self.generation == request {
                    self.transaction.discardPending()
                    self.finishMutation(.failure(CancellationError()))
                    self.isResponding = false
                    self.activeRequest = nil
                    let latest = latestSession.map { String(describing: $0.transcript) } ?? self.completedTranscript.map { String(describing: $0) }
                    let transcripts = [failedTranscript.map { "Before recovery:\n" + $0 }, latest.map { failedTranscript == nil ? $0 : "After recovery:\n" + $0 }].compactMap { $0 }
                    // A committed mutation must never leave a session backed by the old snapshot.
                    if self.mutationCommittedVersion != nil {
                        let trace = self.executionDiagnostics
                        self.clearDocumentContext()
                        self.executionDiagnostics = trace
                    }
                    self.mutationCommittedVersion = nil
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
                var session = try await self.conversationSession(for: document)
                latestSession = session
                let prompt = question
                self.tokenDiagnostics.removeAll {
                    $0.hasPrefix("Latest user question:") || $0.hasPrefix("Latest submitted prompt:") || $0.hasPrefix("Latest retry prompt:")
                }
                if let questionTokens = try? await self.model.tokenCount(for: question) {
                    guard self.generation == request, !Task.isCancelled else { return }
                    self.tokenDiagnostics.append("Latest user question: \(questionTokens) tokens")
                    self.tokenDiagnostics.append("Latest submitted prompt: \(questionTokens) tokens")
                }
                guard self.generation == request, !Task.isCancelled else { return }
                guard self.snapshot().map(DocumentVersion.init) == version else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed before the query. Ask again."))
                    return
                }
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request error:") || $0.hasPrefix("Latest turn tool diagnostics:") || $0.hasPrefix("Latest response tool markup:") || $0.hasPrefix("Native transcript may omit") }
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest inference attempt ") || $0.hasPrefix("Context recovery:") }
                let response: LanguageModelSession.Response<String>
                do {
                    response = try await self.respond(session, prompt: prompt, attempt: 1, request: request)
                } catch let error as LanguageModelError {
                    guard case .contextSizeExceeded = error else { throw error }
                    // Never replay a turn that has already staged a mutation.
                    if self.mutationAttempted { throw StructuralContextError.mutationTurnExceeded }
                    guard self.generation == request, !Task.isCancelled else { return }
                    guard self.snapshot().map(DocumentVersion.init) == version else {
                        self.discardStaleDocument(version)
                        self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
                        return
                    }
                    failedTranscript = String(describing: session.transcript)
                    // Only the last successful transcript is eligible for replay.
                    // The failed prompt and its partial tool activity are excluded.
                    let previous = self.completedTranscript ?? Transcript(entries: session.transcript.prefix(1))
                    guard let condensed = Self.recoveryTranscript(previous) else {
                        self.tokenDiagnostics.append("Context recovery: skipped; no completed turns to remove.")
                        failedTranscript = nil
                        throw error
                    }
                    self.tokenDiagnostics.append("Context recovery: reduced retained conversation from \(Array(previous).count) to \(Array(condensed).count) entries.")
                    self.completedTranscript = condensed
                    self.session = nil
                    latestSession = nil
                    session = try await self.conversationSession(for: document)
                    latestSession = session
                    self.emit("session.rollover")
                    if let retryTokens = try? await self.model.tokenCount(for: prompt) {
                        guard self.generation == request, !Task.isCancelled else { return }
                        self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest retry prompt:") }
                        self.tokenDiagnostics.append("Latest retry prompt: \(retryTokens) tokens")
                    }
                    // Exactly one retry. A second context error reaches the outer catch.
                    response = try await self.respond(session, prompt: prompt, attempt: 2, request: request)
                }
                guard self.generation == request, !Task.isCancelled else { return }
                guard self.snapshot().map(DocumentVersion.init) == (self.mutationCommittedVersion ?? version) else {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again to read the current values."))
                    return
                }
                self.completedTranscript = session.transcript
                self.recordNativeToolDiagnostics(session.transcript, expected: self.registeredToolNames)
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest turn tool diagnostics:") || $0.hasPrefix("Latest response tool markup:") || $0.hasPrefix("Native transcript may omit") }
                self.tokenDiagnostics += SBJAIProviderDiagnostics.turnDiagnostics(session.transcript, response: response.content)
                self.messages.append(.init(speaker: .assistant, text: response.content))
            } catch {
                guard self.generation == request, !Task.isCancelled else { return }
                self.session = nil
                if let latestSession {
                    self.recordNativeToolDiagnostics(latestSession.transcript, expected: self.registeredToolNames)
                    self.tokenDiagnostics.append("Native transcript may omit the failed turn; use the direct execution trace for actual invocations.")
                }
                self.tokenDiagnostics.removeAll { $0.hasPrefix("Latest request error:") }
                self.tokenDiagnostics.append("Latest request error: \(String(reflecting: error))")
                if self.snapshot().map(DocumentVersion.init) != (self.mutationCommittedVersion ?? version) {
                    self.discardStaleDocument(version)
                    self.messages.append(.init(speaker: .error, text: "The document changed during the query. Ask again."))
                } else {
                    self.emit("request.failed")
                    if let modelError = error as? LanguageModelError,
                       case .contextSizeExceeded(let details) = modelError {
                        self.messages.append(.init(speaker: .error, text:
                            "Model context exceeded (\(details.tokenCount) tokens; limit \(details.contextSize)). Instructions, tools, conversation and read results share this limit. The current context leaves insufficient room for generation. Try a more compact encoding or a model with a larger context window."))
                    } else {
                        self.messages.append(.init(speaker: .error, text: error.localizedDescription))
                    }
                }
            }
        }
    }

    private func respond(_ session: LanguageModelSession, prompt: String, attempt: Int, request: Int) async throws -> LanguageModelSession.Response<String> {
        let started = ContinuousClock.now
        let trace = toolTrace
        trace?.reset()
        if let trace { activeTraceAttempt = (trace, 0, attempt) }
        defer {
            if generation == request {
                if let trace { executionDiagnostics += trace.diagnostics(from: 0, attempt: attempt) }
                activeTraceAttempt = nil
                tokenDiagnostics.append("Latest inference attempt \(attempt) duration: \(started.duration(to: .now))")
            }
        }
        return try await session.respond(to: prompt)
    }

    /// Retry only when completed conversation history can actually be removed.
    static func recoveryTranscript(_ transcript: Transcript) -> Transcript? {
        let entries = Array(transcript)
        let baseline = Transcript(entries: entries.prefix(1).filter {
            if case .instructions = $0 { return true }
            return false
        })
        let condensed = condensedTranscript(transcript)
        guard Array(condensed).count > Array(baseline).count else { return nil }
        if Array(condensed).count < entries.count { return condensed }
        return baseline
    }

    /// Retain the original instructions and at most two complete prompt transactions.
    /// Keep all native entries between each prompt and its completed response.
    static func condensedTranscript(_ transcript: Transcript) -> Transcript {
        let entries = Array(transcript)
        var retained: [Transcript.Entry] = []
        if let first = entries.first, case .instructions = first { retained.append(first) }
        let starts = entries.indices.filter { index in
            if case .prompt = entries[index] { return true }
            return false
        }
        var completed: [ArraySlice<Transcript.Entry>] = []
        for (offset, start) in starts.enumerated() {
            let end = offset + 1 < starts.count ? starts[offset + 1] : entries.count
            let turn = entries[start..<end]
            if let last = turn.last, case .response = last { completed.append(turn) }
        }
        for turn in completed.suffix(2) { retained.append(contentsOf: turn) }
        return Transcript(entries: retained)
    }

    private func discardStaleDocument(_ version: DocumentVersion) {
        if snapshot()?.id != version.id { messages = [] }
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
        sessionInstructions = nil
        tokenDiagnostics = []
        completedTranscript = nil
        frameworkTranscript = nil
    }

    private func invalidateRequest() {
        transaction.discardPending()
        finishMutation(.failure(CancellationError()))
        mutationAttempted = false
        mutationCommittedVersion = nil
        sessionToolID = nil
        generation += 1
        activeRequest?.cancel()
        activeRequest = nil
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
        invalidateRequest()
        if let trace {
            executionDiagnostics += trace.trace.diagnostics(from: trace.offset, attempt: trace.attempt)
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
#endif
