import Foundation
import Observation
import SBJStructure

/// Conversation lifecycle. Structural communication is delegated to the bridge.
@MainActor
@Observable
public final class SBJAssistant<Root> {
    private let host: SBJAIHost<Root>
    private let configuration: SBJAIConfiguration
    private let model: SBJModelLifecycle
    private let session: SBJSessionLifecycle
    @ObservationIgnored private let commandLifecycle = SBJCommandLifecycle()
    @ObservationIgnored private var operation: UUID?
    @ObservationIgnored private var responseTask: Task<Void, Never>?
    @ObservationIgnored private var turnWatchdog: Task<Void, Never>?
    @ObservationIgnored private var turnCompletion: SBJTurnCompletion?
    @ObservationIgnored private var activeAudits: [SBJPreparationAudit] = []
    @ObservationIgnored private var preparationWaiters = 0
    @ObservationIgnored private var subscribers: [UUID: AsyncStream<SBJAssistantEvent>.Continuation] = [:]
    @ObservationIgnored private var conversationID = UUID()
    @ObservationIgnored private var bridge: SBJCommunicationBridge<Root>?
    @ObservationIgnored private var completedHistory: [SBJAIModelInput.Message] = []
    public let diagnostics = SBJAssistantDiagnostics()
    public private(set) var commandAcknowledgments: [UUID: SBJAICommandAcknowledgment] = [:]
    private var journal: [SBJAIAudit.Event] = []
    @ObservationIgnored private var auditContentIndex = SBJAuditContentIndex()
    @ObservationIgnored private var lastAvailability: SBJAIAvailability?
    public private(set) var provisionalText: String? {
        didSet { if oldValue != provisionalText { publish(.provisionalTextChanged(provisionalText)) } }
    }
    public private(set) var messages: [SBJAssistantMessage] = []
    public private(set) var feedback: [SBJAssistantFeedback] = []

    public func recordFeedback(_ category: SBJAssistantFeedback.Category, messageID: UUID) {
        guard messages.contains(where: { $0.id == messageID && $0.role == .assistant }) else { return }
        feedback.append(.init(messageID: messageID, category: category))
    }
    public func deleteFeedback() { feedback.removeAll() }
    public private(set) var activity: SBJAssistantActivity = .idle
    public private(set) var progress: SBJAssistantProgress? {
        didSet { if oldValue != progress { publish(.progressChanged(progress)) } }
    }

    public init(host: SBJAIHost<Root>, configuration: SBJAIConfiguration = .init()) {
        self.host = host
        self.configuration = configuration
        let model = SBJModelLifecycle(configuration: configuration)
        self.model = model
        session = SBJSessionLifecycle(model: model)
        commandLifecycle.observer = { [weak self] id, acknowledgment in
            guard let self else { return }
            self.commandAcknowledgments[id] = acknowledgment
            switch acknowledgment {
            case .indeterminate: self.diagnostics.record(.commandIndeterminate, turnID: self.operation)
            case .notExecuted: self.diagnostics.record(.commandNotExecuted, turnID: self.operation)
            case .executed: break
            }
            self.record(.execution, "Command \(id): \(acknowledgment)", turn: nil)
            self.publish(.commandAcknowledged(id, acknowledgment))
        }
    }

    public var availability: SBJAIAvailability { model.availability }
    var isModelPrepared: Bool { model.prepared }
    public private(set) var pendingReview: SBJAIReview?

    /// Prepare inference resources without reading the document or creating a session.
    public func prepare() async throws {
        preparationWaiters += 1
        refreshActivity()
        defer {
            preparationWaiters -= 1
            refreshActivity()
            publishAvailability()
        }
        try await model.prepare()
    }

    /// Measure provider resources; nil means the measurement is unsupported.
    public func contextCapacity() async throws -> Int? {
        let conversation = conversationID
        let value = try await model.contextCapacity()
        recordMeasurement("contextCapacity", value: value, conversation: conversation)
        return value
    }

    public func tokenCount(for content: String) async throws -> Int? {
        let conversation = conversationID
        let value = try await model.tokenCount(for: content)
        recordMeasurement("tokenCount", value: value, conversation: conversation)
        return value
    }

    /// Continue the conversation; structural access is capability-gated and on demand.
    public func send(_ expression: String) async throws {
        try Task.checkCancellation()
        guard operation == nil, pendingReview == nil else { throw SBJAIError.operationInProgress }
        let id = UUID()
        operation = id
        progress = .preparingModel
        provisionalText = nil
        refreshActivity()
        appendMessage(role: .user, text: expression)
        recordContent(.userInput, "", contents: [.init(name: "", text: expression)], turn: id, exchange: nil)
        let history = completedHistory
        let completion = SBJTurnCompletion()
        turnCompletion = completion
        responseTask = Task { @MainActor [weak self] in
            guard let self else { completion.finish(.failure(CancellationError())); return }
            do {
                let result = try await self.communicate(expression: expression, turn: id, history: history)
                completion.finish(.success(result))
            } catch {
                completion.finish(.failure(error))
            }
        }
        let timeout = configuration.resourceLimits.turnTimeoutSeconds
        turnWatchdog = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(timeout)) }
            catch { return }
            guard let self, self.operation == id, !completion.isFinished else { return }
            self.abortTurn(id, error: SBJAIError.turnTimeout)
        }
        defer {
            if operation == id {
                turnWatchdog?.cancel()
                turnWatchdog = nil
                turnCompletion = nil
                operation = nil
                responseTask = nil
                provisionalText = nil
                progress = nil
                refreshActivity()
                publishAvailability()
            }
        }
        do {
            let output = try await withTaskCancellationHandler {
                try await completion.wait()
            } onCancel: {
                Task { @MainActor [weak self] in
                    self?.abortTurn(id, error: CancellationError())
                }
            }
            try checkCurrent(id)
            guard case .text(let text) = output else { throw SBJAIError.unexpectedModelOutput }
            completedHistory.append(.historicalTurn(user: expression, assistant: text))
            let message = appendMessage(role: .assistant, text: text)
            record(.lifecycle, "Completed assistant message ID: \(message.id)", turn: id)
            pendingReview = bridge?.pendingReview
            if let pendingReview { publish(.reviewRequested(pendingReview)) }
        } catch {
            if operation == id {
                bridge?.discardProposal()
                session.invalidate()
                record(.lifecycle, String(describing: error), turn: id)
                let code: SBJAssistantDiagnosticEvent.Code
                if error is CancellationError { code = .requestCancelled }
                else if error as? SBJAIError == .contextLimit { code = .contextLimited }
                else if error as? SBJAIError == .communicationLimit { code = .communicationLimited }
                else { code = .requestFailed }
                diagnostics.record(code, turnID: id)
                if !Task.isCancelled { appendError(error) }
            }
            throw error
        }
    }

    private func checkCurrent(_ id: UUID) throws {
        try Task.checkCancellation()
        guard operation == id else { throw CancellationError() }
    }

    private func communicate(expression: String, turn id: UUID,
                             history: [SBJAIModelInput.Message]) async throws -> SBJAIModelOutput {
        let acknowledgments = commandAcknowledgments.sorted { $0.key.uuidString < $1.key.uuidString }
        let context: [SBJAIModelInput.Message] = acknowledgments.isEmpty ? [] : [.context(
            "Authoritative host command acknowledgments (not model statements):\n" + acknowledgments.map {
                "Command \($0.key): \($0.value)"
            }.joined(separator: "\n"))]
        let input = SBJAIModelInput(messages: context + [.user(expression)])
        let audit = SBJPreparationAudit(sink: { [weak self] kind, payload, contents in
            guard let self, self.operation == id else { return nil }
            return self.recordContent(kind, payload, contents: contents, turn: id, exchange: nil)
        })
        defer { audit.flush("Incomplete turn preparation") }
        activeAudits.append(audit)
        defer { audit.flush("Turn resources"); activeAudits.removeAll { $0 === audit } }
        audit.recordContent(.lifecycle, name: "Requested configuration", text: configuration.auditSelectionDescription)
        audit.record(.lifecycle, "Preparing inference model.")
        try await model.prepare()
        try checkCurrent(id)
        progress = .preparingContext
        audit.record(.lifecycle, "Inference model prepared; measuring context capacity.")
        let capacity = try await audit.measure("contextCapacity") { try await model.contextCapacity().flatMap { $0 > 0 ? $0 : nil } }
        audit.flush("Capacity")
        audit.record(.lifecycle, "Measuring user prompt tokens.")
        let currentPrompt = context.isEmpty ? expression : input.auditDescription
        let promptTokens = try await audit.measure("userPromptTokens") { try await model.tokenCount(for: currentPrompt) }
        try checkCurrent(id)
        audit.flush("Model resources")
        let policy = SBJCommunicationResourcePolicy(
            capacity: capacity,
            promptTokens: promptTokens,
            configuration: configuration
        )
        // Providers remain text-only unless they explicitly implement the
        // registration/continuation contract. Do not read an unconnected host.
        guard model.supportsStructuralTools, let type = host.schemaType else {
            let capabilities: SBJAIInstructions.Capabilities = []
            let instructions = SBJAIInstructions(context: .init(capabilities: capabilities,
                domainInstructions: configuration.domainInstructions, enablesNaturalConversation: configuration.enablesNaturalConversation, verbosity: configuration.verbosity,
                knowledgeGuidance: nil, encodingGuidance: nil, strategyGuidance: nil, examples: nil, dataDefinition: nil))
            let identity = SBJSessionIdentity(configuration: .init(instructions: instructions.text, tools: [], communication: configuration.communication, streamsResponses: configuration.streamsResponses, maximumResponseTokens: configuration.resourceLimits.maximumResponseTokens, maximumGuidedCorrectionAttempts: configuration.resourceLimits.maximumGuidedCorrectionAttempts),
                capabilities: capabilities, catalogNamespace: nil, initialContextIdentity: nil)
            let registrationAuditID = audit.recordRegistration(identity.configuration, instructions: instructions, initialContext: nil)
            audit.flush("Registration size")
            let overhead = try await audit.measureRegistration(identity.configuration, model: model)
            audit.flush("Native registration")
            try await audit.measureInstructions(instructions, model: model)
            audit.flush("Instruction contributions")
            try checkCurrent(id)
            guard audit.recordBudget(policy: policy, overhead: overhead, bytes: 0, automatic: false, schema: nil) else {
                audit.record(.lifecycle, "Registration context limit; no session or inference was attempted.")
                throw SBJAIError.contextLimit
            }
            let occupied = try await measuredOccupancy(for: identity, turn: id)
            if policy.shouldReplace(occupied: occupied, exchanges: session.completedExchanges) {
                session.invalidate()
                record(.lifecycle, "Replaced text session before context exhaustion.", turn: id)
            }
            for attempt in 0..<2 {
                try checkCurrent(id)
                progress = .preparingContext
                let reused = !session.requiresReplacement(for: identity)
                let restored = reused ? [] : try await projectHistory(history, budget: policy.historyBudget(overhead: overhead), maximumTurns: attempt == 0 ? policy.limits.maximumHistoryTurns : 0, turn: id).messages
                let includesHistory = restored.contains { if case .historicalTurn = $0 { return true }; return false }
                var inferenceStarted = false
                do {
                    return try await exchangeLoop(input: input, identity: identity, registrationAuditID: registrationAuditID, history: restored, turn: id, bridgeTurn: nil,
                                                  inferenceStarted: { inferenceStarted = true })
                } catch SBJAIError.contextLimit {
                    try checkCurrent(id)
                    guard attempt == 0, inferenceStarted, reused || includesHistory else {
                        record(.lifecycle, "Text-only context limit; no retry with identical fresh context.", turn: id)
                        throw SBJAIError.contextLimit
                    }
                    session.invalidate()
                    record(.lifecycle, "Text-only context limit; replacing session once with minimal history.", turn: id)
                }
            }
            throw SBJAIError.contextLimit
        }
        let connected: SBJCommunicationBridge<Root>
        if let bridge { connected = bridge }
        else {
            connected = SBJCommunicationBridge(type: type, host: host, configuration: configuration, commandLifecycle: commandLifecycle)
            bridge = connected
        }

        // Only read-only sessions may retry a failed turn. Effectful sessions
        // must not replay requests that could already have executed.
        let initialCapabilities = connected.capabilities()
        let permitsRetry = initialCapabilities.intersection([.mutations, .commands]).isEmpty
        var dropRestoredHistory = false
        for attempt in 0..<2 {
            try checkCurrent(id)
            progress = .preparingContext
            let capabilities = initialCapabilities
            let plan: SBJCommunicationPlan
            do {
                plan = try await connected.plan(capabilities: capabilities, policy: policy, model: model, recovering: attempt > 0, audit: audit)
            } catch {
                try checkCurrent(id)
                audit.record(.lifecycle, "Registration preparation failed: \(String(reflecting: error)). No retry of rejected registration.")
                throw error
            }
            try checkCurrent(id)
            var reused = false
            var includesHistory = false
            var inferenceStarted = false
            do {
                record(.disclosurePolicy, "Requested schema: \(configuration.knowledgeIntegration.schema); effective: \(plan.schema); requested nomenclature: \(configuration.knowledgeIntegration.nomenclature); effective: \(plan.nomenclature)", turn: id)
                audit.metric("registrationAndInitialSchemaTokens", plan.overheadTokens)
                var occupied = try await measuredOccupancy(for: plan.identity, turn: id)
                audit.metric("transcriptTokensBeforeTurn", occupied)
                if policy.shouldReplace(occupied: occupied, exchanges: session.completedExchanges) {
                    session.invalidate()
                    occupied = nil
                    record(.lifecycle, "Replaced session before context exhaustion (measured or bounded unmeasured exchanges).", turn: id)
                }
                let restored: HistoryProjection
                reused = !session.requiresReplacement(for: plan.identity)
                if !reused {
                    audit.record(.lifecycle, "Projecting completed history for replacement session.")
                    do {
                        restored = try await projectHistory(history, budget: policy.historyBudget(overhead: plan.overheadTokens), maximumTurns: dropRestoredHistory ? 0 : policy.limits.maximumHistoryTurns, turn: id)
                    } catch {
                        audit.record(.lifecycle, "History projection failed: \(String(reflecting: error))")
                        throw error
                    }
                } else { restored = .init(messages: [], tokens: 0) }
                includesHistory = restored.messages.contains { if case .historicalTurn = $0 { return true }; return false }
                try checkCurrent(id)
                audit.metric("restoredHistoryTokens", restored.tokens)
                let evidenceTokens = policy.evidenceTokens(overhead: plan.overheadTokens, occupied: occupied).flatMap { remaining in
                    restored.tokens.map { max(0, remaining - $0) }
                }
                audit.metric("availableStructuralEvidenceTokens", evidenceTokens)
                audit.flush("Turn context and evidence budget")
                let exchange = SBJBridgeTurn(bridge: connected, model: model, capabilities: capabilities, policy: policy,
                    evidenceTokens: evidenceTokens, journal: { [weak self] kind, payload, exchange in
                        guard let self, self.operation == id else { return }
                        self.record(kind, payload, turn: id, exchange: exchange)
                    }, isCurrent: { [weak self] in self?.operation == id }, reportProgress: { [weak self] phase in
                        guard let self, self.operation == id else { return }
                        self.progress = phase
                    }, reportFailure: { [weak self] failure in
                        guard let self, self.operation == id else { return }
                        let code: SBJAssistantDiagnosticEvent.Code
                        switch failure {
                        case .unauthorized: code = .policyDenied
                        case .validationFailed, .invalidArgument: code = .validationFailed
                        case .staleRevision, .staleReference: code = .staleReference
                        case .ambiguousSelection, .invalidSelection, .unresolvedAddress: code = .invalidSelection
                        case .resourceLimit: code = .communicationLimited
                        default: code = .toolFailure
                        }
                        self.diagnostics.record(code, turnID: id)
                    })
                defer { exchange.finish() }
                let staticContext: [SBJAIModelInput.Message] = plan.initialContext.isEmpty ? [] : [.context(plan.initialContext)]
                return try await exchangeLoop(input: input, identity: plan.identity, registrationAuditID: plan.registrationAuditID, history: staticContext + restored.messages, turn: id, bridgeTurn: exchange,
                                              inferenceStarted: { inferenceStarted = true })
            } catch SBJAIError.contextLimit {
                audit.flush("Incomplete turn context preparation")
                try checkCurrent(id)
                let smallerDisclosure = configuration.knowledgeIntegration.schema == .automatic && plan.schema != .discovery
                guard attempt == 0, permitsRetry, connected.capabilities().intersection([.mutations, .commands]).isEmpty,
                      (inferenceStarted && (reused || includesHistory)) || smallerDisclosure else {
                    record(.lifecycle, "Context limit; no safe retry with a reduced context (or retry already used).", turn: id)
                    throw SBJAIError.contextLimit
                }
                // Reused sessions can discard their transcript and restore bounded
                // completed turns. A fresh session can only progress by reducing
                // its actual restored history or automatic static disclosure.
                dropRestoredHistory = inferenceStarted && !reused && includesHistory
                session.invalidate()
                record(.lifecycle, "Context limit reached; retrying once with a fresh session and bounded completed history. reusedTranscript=\(reused), reduceRestoredHistory=\(dropRestoredHistory), reduceAutomaticDisclosure=\(smallerDisclosure)", turn: id)
            }
        }
        throw SBJAIError.contextLimit
    }

    private func measuredOccupancy(for identity: SBJSessionIdentity, turn id: UUID) async throws -> Int? {
        do {
            let value = try await session.contextTokens(matching: identity)
            try checkCurrent(id)
            return value.flatMap { $0 >= 0 ? $0 : nil }
        } catch {
            try checkCurrent(id)
            if error is CancellationError { throw error }
            return nil
        }
    }

    private struct HistoryProjection {
        let messages: [SBJAIModelInput.Message]
        let tokens: Int?
    }

    private func projectHistory(_ history: [SBJAIModelInput.Message], budget: Int?, maximumTurns: Int, turn id: UUID) async throws -> HistoryProjection {
        var selected: [(message: SBJAIModelInput.Message, bytes: Int, tokens: Int?)] = []
        var bytes = 0
        var measured = 0
        var knowsTokens = budget != nil
        let maximumBytes = configuration.resourceLimits.maximumHistoryBytes
        for message in history.reversed() {
            guard case .historicalTurn(let user, let answer) = message else { continue }
            let text = "Prior user: \(user.debugDescription)\nPrior assistant: \(answer.debugDescription)"
            let length = text.utf8.count
            guard selected.count < maximumTurns, length <= maximumBytes - bytes else { break }
            let count = knowsTokens ? try await model.optionalTokenCount(for: text) : nil
            if let budget, knowsTokens, let count {
                guard count <= budget - measured else { break }
                measured += count
            } else { knowsTokens = false }
            try checkCurrent(id)
            selected.append((message, length, count))
            bytes += length
        }
        if selected.count == history.count {
            return .init(messages: selected.reversed().map { $0.message }, tokens: knowsTokens ? measured : nil)
        }
        // The disclosure notice is part of the budget, not free overhead. Keep
        // the newest complete turns and remove the oldest until the notice fits.
        while true {
            let notice = "Earlier conversation omitted (\(history.count - selected.count) completed turns). Ask the User if missing context matters; obtain current structural evidence when available."
            let length = notice.utf8.count
            let count = knowsTokens ? try await model.optionalTokenCount(for: notice) : nil
            try checkCurrent(id)
            let tokenFits: Bool
            if knowsTokens, let count, let budget { tokenFits = count <= budget - measured }
            else { tokenFits = true }
            if length <= maximumBytes - bytes && tokenFits {
                record(.lifecycle, notice, turn: id)
                return .init(messages: [.context(notice)] + selected.reversed().map { $0.message },
                             tokens: knowsTokens ? count.map { measured + $0 } : nil)
            }
            guard let removed = selected.popLast() else { throw SBJAIError.contextLimit }
            bytes -= removed.bytes
            measured -= removed.tokens ?? 0
        }
    }

    private func exchangeLoop(input first: SBJAIModelInput, identity: SBJSessionIdentity,
                              registrationAuditID: UUID?, history: [SBJAIModelInput.Message], turn id: UUID,
                              bridgeTurn: SBJBridgeTurn<Root>?,
                              inferenceStarted: @MainActor () -> Void) async throws -> SBJAIModelOutput {
        var input = first
        var restored = history
        while true {
            try checkCurrent(id)
            try bridgeTurn?.checkActive()
            let exchange = UUID()
            provisionalText = nil
            let exchangeAudit = SBJPreparationAudit(sink: { [weak self] kind, payload, contents in
                guard let self, self.operation == id else { return nil }
                return self.recordContent(kind, payload, contents: contents, turn: id, exchange: exchange)
            })
            activeAudits.append(exchangeAudit)
            defer { exchangeAudit.flush("Inference resources"); activeAudits.removeAll { $0 === exchangeAudit } }
            let output = try await session.respond(to: input, identity: identity, history: restored, observe: { [weak self] delivered, replacement in
                guard let self, self.operation == id else { return }
                inferenceStarted()
                if replacement {
                    if let registrationAuditID {
                        self.record(.sessionConfiguration, "Provider session uses prepared registration: audit event \(registrationAuditID.uuidString)", turn: id, exchange: exchange)
                    } else {
                        // A cancelled preparation must not claim that an absent audit record exists.
                        self.recordContent(.sessionConfiguration, identity.configuration.auditRegistrationDescription,
                            contents: [.init(name: "Instructions", text: identity.configuration.instructions)] + identity.configuration.tools.flatMap(\.auditContents), turn: id, exchange: exchange)
                    }
                }
                self.recordContent(.modelInput, "", contents: delivered.auditContents, turn: id, exchange: exchange)
            }, observeProvider: { [weak self] observation in
                guard let self, self.operation == id else { return }
                switch observation {
                case .progress(let phase): self.progress = phase
                case .lifecycle(let payload):
                    exchangeAudit.flush("Inference resources")
                    self.record(.lifecycle, payload, turn: id, exchange: exchange)
                case .submittedPayload(let payload):
                    self.recordContent(.providerInput, "", contents: [.init(name: "", text: payload)], turn: id, exchange: exchange)
                case .submittedPrompt(let parts, let guidedSchemaIncluded):
                    let summary = guidedSchemaIncluded.map { included in
                        included ? "Native guided schema included in prompt." : "Native guided schema reused for decoding."
                    } ?? "Native text prompt."
                    let contents = parts.enumerated().map { offset, text in
                        SBJAuditContent(name: parts.count == 1 ? "Prompt" : "Prompt fragment \(offset + 1)", text: text)
                    }
                    self.recordContent(.providerInput, summary, contents: contents, turn: id, exchange: exchange)
                case .receivedPayload(let payload):
                    self.recordContent(.providerOutput, "", contents: [.init(name: "", text: payload)], turn: id, exchange: exchange)
                case .provisionalText(let text):
                    let next = text.isEmpty ? nil : text
                    if next != nil { self.progress = .responding }
                    guard self.provisionalText != next else { return }
                    self.provisionalText = next
                    self.recordContent(.providerProvisionalOutput, "", contents: [.init(name: "", text: text)], turn: id, exchange: exchange)
                case .resourceMeasurement(let name, let value): exchangeAudit.metric(name, value)
                }
            }, observeLifecycle: { [weak self] payload in
                guard let self, self.operation == id else { return }
                self.record(.lifecycle, payload, turn: id, exchange: exchange)
            }, executeTool: { call in
                guard let bridgeTurn else { throw SBJAIError.unsupportedModelInput }
                return try await bridgeTurn.execute(call)
            })
            try checkCurrent(id)
            try bridgeTurn?.checkActive()
            provisionalText = nil
            exchangeAudit.flush("Inference resources")
            recordContent(.modelOutput, "", contents: [.init(name: "", text: output.auditDescription)], turn: id, exchange: exchange)
            switch output {
            case .text: return output
            case .toolCalls(let calls):
                guard let bridgeTurn, !calls.isEmpty,
                      identity.configuration.communication != .guided || calls.count == 1 else { throw SBJAIError.unexpectedModelOutput }
                var results: [SBJAIModelInput.Message] = []
                for call in calls {
                    let content = try await bridgeTurn.execute(call)
                    results.append(.toolResult(id: call.id, content: content))
                }
                input = .init(messages: results)
                restored = []
            }
        }
    }

    public func review(_ id: UUID, decision: SBJAIReviewDecision) async throws {
        try Task.checkCancellation()
        guard operation == nil, pendingReview?.id == id, let bridge else { throw SBJAIError.operationInProgress }
        defer { pendingReview = nil; refreshActivity(); session.invalidate() }
        record(.review, "Review \(id): \(decision)", turn: nil)
        do {
            let receipt = try await bridge.resolveReview(id, decision: decision)
            record(.execution, String(reflecting: receipt), turn: nil)
            let outcome: SBJAIReviewOutcome
            let text: String
            switch receipt.disposition {
            case .committed: outcome = .committed; text = "Document changes committed."
            case .dispatched: outcome = .dispatched; text = "Command dispatched; execution is not yet confirmed."
            case .acknowledged(let acknowledgment):
                outcome = .acknowledged(acknowledgment)
                text = Self.commandStatus(acknowledgment)
            case .rejected: outcome = .rejected; text = "Proposal rejected."; diagnostics.record(.proposalRejected, turnID: nil)
            case .invalidated: outcome = .invalidated; text = "Proposal invalidated."; diagnostics.record(.proposalInvalidated, turnID: nil)
            }
            publish(.reviewResolved(id, outcome))
            let message = appendMessage(role: .assistant, text: text)
            record(.lifecycle, "Completed host review message ID: \(message.id); review ID: \(id)", turn: nil)
            completedHistory.append(.historicalTurn(user: "Review outcome", assistant: text))
        } catch {
            record(.execution, String(reflecting: error), turn: nil)
            diagnostics.record(.reviewFailed, turnID: nil)
            publish(.reviewResolved(id, .failed(String(describing: error))))
            appendError(error)
            throw error
        }
    }

    /// Notify the assistant of an independent host change. Preserve completed
    /// conversation and static declarations, but never reuse stale runtime evidence.
    public func synchronize() throws {
        let invalidated = pendingReview?.id
        cancel()
        bridge?.invalidateRuntime()
        session.invalidate()
        if let invalidated { publish(.reviewResolved(invalidated, .invalidated)) }
        record(.lifecycle, "Host document synchronized; runtime evidence invalidated.", turn: nil)
    }

    /// Ends the caller's turn promptly even if the provider does not cooperate
    /// with cancellation. Late results cannot enter the replacement session.
    private func abortTurn(_ id: UUID, error: Error) {
        guard operation == id else { return }
        for audit in activeAudits { audit.flush("Interrupted inference resources") }
        activeAudits.removeAll(keepingCapacity: true)
        let timedOut = (error as? SBJAIError) == .turnTimeout
        record(.lifecycle, timedOut ? "Inference timed out; invalidating session." : "Inference cancelled", turn: id)
        diagnostics.record(timedOut ? .communicationLimited : .requestCancelled, turnID: id)
        turnWatchdog?.cancel()
        turnWatchdog = nil
        responseTask?.cancel()
        responseTask = nil
        operation = nil
        session.invalidate()
        model.cancelPreparation()
        bridge?.discardProposal()
        pendingReview = nil
        provisionalText = nil
        progress = nil
        let completion = turnCompletion
        turnCompletion = nil
        if timedOut { appendError(error) }
        refreshActivity()
        publishAvailability()
        completion?.finish(.failure(error))
    }

    /// Cancel inference and invalidate uncertain session history.
    public func cancel() {
        if let id = operation { abortTurn(id, error: CancellationError()) }
        if pendingReview != nil { diagnostics.record(.proposalInvalidated, turnID: nil) }
        bridge?.discardProposal()
        pendingReview = nil
        model.cancelPreparation()
        provisionalText = nil
        refreshActivity()
    }

    /// Reset the conversation without discarding prepared model resources.
    public func reset() throws {
        cancel()
        session.invalidate()
        messages.removeAll()
        completedHistory.removeAll()
        bridge = nil
        conversationID = UUID()
        record(.lifecycle, "Conversation reset", turn: nil)
    }

    public func events() -> AsyncStream<SBJAssistantEvent> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<SBJAssistantEvent>.makeStream()
        subscribers[id] = continuation
        continuation.onTermination = { @Sendable [weak self] _ in
            Task { @MainActor in self?.subscribers.removeValue(forKey: id) }
        }
        continuation.yield(.availabilityChanged(availability))
        continuation.yield(.activityChanged(activity))
        continuation.yield(.progressChanged(progress))
        continuation.yield(.provisionalTextChanged(provisionalText))
        return stream
    }

    public func audit() -> SBJAIAudit { .init(events: journal) }

    static func commandStatus(_ acknowledgment: SBJAICommandAcknowledgment) -> String {
        switch acknowledgment {
        case .executed(let text): return "Host confirmed command execution: " + text
        case .notExecuted(let text): return "Host confirmed command did not execute: " + text
        case .indeterminate(let text): return "Command outcome indeterminate; do not retry: " + text
        }
    }

    /// Insert an application-originated status into the live transcript and event stream.
    /// This is presentation evidence, not user intent, model output, inference history,
    /// or permission to invoke a command. It is safe during an active turn or review.
    public func appendStatus(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        appendMessage(role: .status, text: text)
    }

	/// Host and presentation failures use the same transcript and event stream.
	/// Report deferred host failures here; throw synchronous commit failures instead.
	/// Errors do not enter provider history or change a completed transaction outcome.
	public func appendError(_ error: Error) {
        guard !(error is CancellationError) else { return }
        appendMessage(role: .error, text: error.localizedDescription)
    }

    @discardableResult
    private func appendMessage(role: SBJAssistantMessage.Role, text: String) -> SBJAssistantMessage {
        let message = SBJAssistantMessage(id: UUID(), role: role, text: text)
        messages.append(message)
        publish(.message(message))
        return message
    }

    private func publish(_ event: SBJAssistantEvent) {
        for continuation in subscribers.values { continuation.yield(event) }
    }

    private func refreshActivity() {
        let next: SBJAssistantActivity = operation != nil ? .communicating : pendingReview.map { .awaitingReview($0.id) } ?? (preparationWaiters > 0 ? .preparing : .idle)
        guard next != activity else { return }
        activity = next
        publish(.activityChanged(next))
    }

    private func publishAvailability() {
        let next = availability
        guard next != lastAvailability else { return }
        lastAvailability = next
        publish(.availabilityChanged(next))
    }

    private func recordMeasurement(_ name: String, value: Int?, conversation: UUID) {
        journal.append(.init(id: UUID(), conversationID: conversation, turnID: nil,
                             exchangeID: nil, timestamp: Date(), kind: .resourceMeasurement,
                             payload: "\(name): \(value.map(String.init) ?? "unknown")"))
    }

    private func record(_ kind: SBJAIAudit.Event.Kind, _ payload: String, turn: UUID?, exchange: UUID? = nil) {
        if kind == .resourceMeasurement {
            recordContent(kind, payload, contents: [], turn: turn, exchange: exchange)
        } else {
            recordContent(kind, "", contents: [.init(name: "", text: payload)], turn: turn, exchange: exchange)
        }
    }

    @discardableResult
    private func recordContent(_ kind: SBJAIAudit.Event.Kind, _ summary: String, contents: [SBJAuditContent],
                               turn: UUID?, exchange: UUID?) -> UUID {
        let id = UUID()
        let payload = auditContentIndex.render(summary, contents: contents, eventID: id)
        let event = SBJAIAudit.Event(id: id, conversationID: conversationID, turnID: turn,
                                     exchangeID: exchange, timestamp: Date(), kind: kind, payload: payload)
        event.append(to: &journal)
        return id
    }
}
