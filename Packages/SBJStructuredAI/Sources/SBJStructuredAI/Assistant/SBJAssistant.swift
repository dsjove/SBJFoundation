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
    @ObservationIgnored private var responseTask: Task<SBJAIModelOutput, Error>?
    @ObservationIgnored private var preparationWaiters = 0
    @ObservationIgnored private var subscribers: [UUID: AsyncStream<SBJAssistantEvent>.Continuation] = [:]
    @ObservationIgnored private var conversationID = UUID()
    @ObservationIgnored private var bridge: SBJCommunicationBridge<Root>?
    @ObservationIgnored private var completedHistory: [SBJAIModelInput.Message] = []
    public let diagnostics = SBJAssistantDiagnostics()
    public private(set) var commandAcknowledgments: [UUID: SBJAICommandAcknowledgment] = [:]
    private var journal: [SBJAIAudit.Event] = []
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
        provisionalText = nil
        refreshActivity()
        appendMessage(role: .user, text: expression)
        record(.userInput, expression, turn: id)
        let history = completedHistory
        let task = Task { @MainActor [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.communicate(expression: expression, turn: id, history: history)
        }
        responseTask = task
        defer {
            if operation == id {
                operation = nil
                responseTask = nil
                provisionalText = nil
                refreshActivity()
                publishAvailability()
            }
        }
        do {
            let output = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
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
        let input = SBJAIModelInput(messages: context + [.user(expression)], tools: [], responseSchema: nil)
        // Old providers remain text-only unless they explicitly implement the
        // registration/continuation contract. Do not read an unconnected host.
        guard model.supportsStructuralTools, let type = host.schemaType else {
            let capabilities: SBJAIInstructions.Capabilities = []
            let instructions = SBJAIInstructions(context: .init(capabilities: capabilities,
                domainInstructions: configuration.domainInstructions, verbosity: configuration.verbosity,
                encodingGuidance: nil, strategyGuidance: nil, examples: nil)).text
            let identity = SBJSessionIdentity(configuration: .init(instructions: instructions, tools: []),
                capabilities: capabilities, catalogNamespace: nil, initialContextIdentity: nil)
            try await model.prepare()
            try checkCurrent(id)
            let capacity = try await model.optionalContextCapacity()
            let promptTokens = try await model.optionalTokenCount(for: context.isEmpty ? expression : input.auditDescription)
            let overhead = try await model.optionalSessionTokenCount(for: identity.configuration)
            let policy = SBJCommunicationResourcePolicy(capacity: capacity, promptTokens: promptTokens)
            try checkCurrent(id)
            guard policy.fitsInitial(overhead: overhead, initialContextBytes: 0, automatic: false, discovery: false) else {
                throw SBJAIError.contextLimit
            }
            let occupied = try await measuredOccupancy(for: identity, turn: id)
            if policy.shouldReplace(occupied: occupied, exchanges: session.completedExchanges) {
                session.invalidate()
                record(.lifecycle, "Replaced text session before context exhaustion.", turn: id)
            }
            for attempt in 0..<2 {
                let restored = session.requiresReplacement(for: identity)
                    ? try await projectHistory(history, budget: policy.historyBudget(overhead: overhead), maximumTurns: attempt == 0 ? policy.maximumHistoryTurns : 0, turn: id).messages : []
                do { return try await exchangeLoop(input: input, identity: identity, history: restored, turn: id, bridgeTurn: nil) }
                catch SBJAIError.contextLimit where attempt == 0 {
                    try checkCurrent(id)
                    session.invalidate()
                    record(.lifecycle, "Text-only context limit; replacing session once with minimal history.", turn: id)
                }
            }
            throw SBJAIError.contextLimit
        }
        try await model.prepare()
        try checkCurrent(id)
        let connected: SBJCommunicationBridge<Root>
        if let bridge { connected = bridge }
        else {
            connected = SBJCommunicationBridge(type: type, host: host, configuration: configuration, commandLifecycle: commandLifecycle)
            bridge = connected
        }
        let capacity = try await model.optionalContextCapacity()
        let currentPrompt = context.isEmpty ? expression : input.auditDescription
        let promptTokens = try await model.optionalTokenCount(for: currentPrompt)
        try checkCurrent(id)
        let policy = SBJCommunicationResourcePolicy(capacity: capacity, promptTokens: promptTokens)
        record(.resourceMeasurement, "contextCapacity: \(capacity.map(String.init) ?? "unknown")", turn: id)
        record(.resourceMeasurement, "userPromptTokens: \(promptTokens.map(String.init) ?? "unknown")", turn: id)

        // Only read-only sessions may retry a failed turn. Effectful sessions
        // must not replay requests that could already have executed.
        let initialCapabilities = connected.capabilities()
        let permitsRetry = initialCapabilities.intersection([.mutations, .commands]).isEmpty
        for attempt in 0..<2 {
            do {
                try checkCurrent(id)
                let capabilities = initialCapabilities
                let plan = try await connected.plan(capabilities: capabilities, policy: policy, model: model, recovering: attempt > 0)
                try checkCurrent(id)
                record(.disclosurePolicy, "Requested schema: \(configuration.initialSchema); effective: \(plan.schema); requested nomenclature: \(configuration.nomenclature); effective: \(plan.nomenclature); schemaUTF8Bytes: \(plan.schemaBytes); initialContextUTF8Bytes: \(plan.initialContextBytes)", turn: id)
                record(.resourceMeasurement, "registrationAndInitialSchemaTokens: \(plan.overheadTokens.map(String.init) ?? "unknown")", turn: id)
                var occupied = try await measuredOccupancy(for: plan.identity, turn: id)
                if let count = occupied { record(.resourceMeasurement, "transcriptTokensBeforeTurn: \(count)", turn: id) }
                if policy.shouldReplace(occupied: occupied, exchanges: session.completedExchanges) {
                    session.invalidate()
                    occupied = nil
                    record(.lifecycle, "Replaced session before context exhaustion (measured or bounded unmeasured exchanges).", turn: id)
                }
                let restored: HistoryProjection
                if session.requiresReplacement(for: plan.identity) {
                    restored = try await projectHistory(history, budget: policy.historyBudget(overhead: plan.overheadTokens), maximumTurns: policy.maximumHistoryTurns, turn: id)
                } else { restored = .init(messages: [], tokens: 0) }
                try checkCurrent(id)
                let evidenceTokens = policy.evidenceTokens(overhead: plan.overheadTokens, occupied: occupied).flatMap { remaining in
                    restored.tokens.map { max(0, remaining - $0) }
                }
                let exchange = SBJBridgeTurn(bridge: connected, model: model, capabilities: capabilities, initialIDs: plan.declarationIDs, policy: policy,
                    evidenceTokens: evidenceTokens, journal: { [weak self] kind, payload, exchange in
                        guard let self, self.operation == id else { return }
                        self.record(kind, payload, turn: id, exchange: exchange)
                    }, isCurrent: { [weak self] in self?.operation == id }, reportFailure: { [weak self] failure in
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
                return try await exchangeLoop(input: input, identity: plan.identity, history: [.context(plan.initialContext)] + restored.messages, turn: id, bridgeTurn: exchange)
            } catch SBJAIError.contextLimit where attempt == 0 && permitsRetry && connected.capabilities().intersection([.mutations, .commands]).isEmpty {
                try checkCurrent(id)
                session.invalidate()
                record(.lifecycle, "Context limit reached; retrying once with a fresh session and bounded completed history.", turn: id)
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
        let maximumBytes = SBJCommunicationResourcePolicy(capacity: nil, promptTokens: nil).maximumHistoryBytes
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
                              history: [SBJAIModelInput.Message], turn id: UUID,
                              bridgeTurn: SBJBridgeTurn<Root>?) async throws -> SBJAIModelOutput {
        var input = first
        var restored = history
        for _ in 0...16 {
            try checkCurrent(id)
            try bridgeTurn?.checkActive()
            let exchange = UUID()
            provisionalText = nil
            let output = try await session.respond(to: input, identity: identity, history: restored, observe: { [weak self] delivered, replacement in
                guard let self, self.operation == id else { return }
                if replacement {
                    bridgeTurn?.markInitialDisclosure()
                    self.record(.sessionConfiguration, identity.configuration.auditDescription + "\n" + self.configuration.auditSelectionDescription, turn: id, exchange: exchange)
                }
                self.record(.modelInput, delivered.auditDescription, turn: id, exchange: exchange)
            }, observeProvider: { [weak self] observation in
                guard let self, self.operation == id else { return }
                switch observation {
                case .submittedPayload(let payload): self.record(.providerInput, payload, turn: id, exchange: exchange)
                case .receivedPayload(let payload): self.record(.providerOutput, payload, turn: id, exchange: exchange)
                case .provisionalText(let text):
                    self.provisionalText = text.isEmpty ? nil : text
                    self.record(.providerProvisionalOutput, text, turn: id, exchange: exchange)
                case .resourceMeasurement(let name, let value): self.record(.resourceMeasurement, "\(name): \(value.map(String.init) ?? "unknown")", turn: id, exchange: exchange)
                }
            }, executeTool: { call in
                guard let bridgeTurn else { throw SBJAIError.unsupportedModelInput }
                return try await bridgeTurn.execute(call)
            })
            try checkCurrent(id)
            try bridgeTurn?.checkActive()
            provisionalText = nil
            record(.modelOutput, output.auditDescription, turn: id, exchange: exchange)
            switch output {
            case .text: return output
            case .structured: throw SBJAIError.unexpectedModelOutput
            case .toolCalls(let calls, _):
                guard let bridgeTurn, !calls.isEmpty,
                      identity.configuration.communication != .guided || calls.count == 1 else { throw SBJAIError.unexpectedModelOutput }
                var results: [SBJAIModelInput.Message] = []
                for call in calls {
                    let content = try await bridgeTurn.execute(call)
                    results.append(.toolResult(id: call.id, content: content))
                }
                input = .init(messages: results, tools: [], responseSchema: nil)
                restored = []
            }
        }
        throw SBJAIError.communicationLimit
    }

    public func review(_ id: UUID, decision: SBJAIReviewDecision) async throws {
        try Task.checkCancellation()
        guard operation == nil, pendingReview?.id == id, let bridge else { throw SBJAIError.operationInProgress }
        defer { pendingReview = nil; refreshActivity(); session.invalidate() }
        record(.review, "Review \(id): \(decision)", turn: nil)
        do {
            let receipt = try bridge.resolveReview(id, decision: decision)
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

    /// Cancel inference and invalidate uncertain session history.
    public func cancel() {
        provisionalText = nil
        if operation != nil {
            record(.lifecycle, "Inference cancelled", turn: operation)
            diagnostics.record(.requestCancelled, turnID: operation)
            responseTask?.cancel()
            responseTask = nil
            operation = nil
            session.invalidate()
        }
        if pendingReview != nil { diagnostics.record(.proposalInvalidated, turnID: nil) }
        bridge?.discardProposal()
        pendingReview = nil
        model.cancelPreparation()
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

    /// Presentation-originated failures use the same conversation and event stream.
    /// Errors are not successful provider history or feedback targets.
    func appendError(_ error: Error) {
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
        journal.append(.init(id: UUID(), conversationID: conversationID, turnID: turn,
                             exchangeID: exchange, timestamp: Date(), kind: kind, payload: payload))
    }
}
