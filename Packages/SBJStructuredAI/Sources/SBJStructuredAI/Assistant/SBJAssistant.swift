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
	// Only the deterministic execution gate is retained here, so a watchdog
	// can release queued callbacks even if the native request never unwinds.
	@ObservationIgnored private var activeBridgeTurn: SBJBridgeTurn<Root>?
	@ObservationIgnored private var activeAudits: [SBJPreparationAudit] = []
	@ObservationIgnored private var preparationWaiters = 0
	@ObservationIgnored private var initialPreparation: Task<Void, Never>?
	@ObservationIgnored private var initialPreparationID: UUID?
	@ObservationIgnored private var preparedTextRegistration: SBJCommunicationPlan?
	// Completion means the warm request was attempted, not that the OS
	// guarantees residency. A failed speculative attempt leaves send usable.
	private var initialPreparationFinished = false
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
		didSet {
			guard oldValue != progress else { return }
			if let progress, let operation {
				// Record the very same typed phase published to the chat. It is
				// rendered with the chat's vocabulary by the audit inspector.
				journal.append(.init(id: UUID(), conversationID: conversationID, turnID: operation,
					exchangeID: nil, timestamp: Date(), kind: .progress, payload: progress.rawValue, progress: progress))
			}
			publish(.progressChanged(progress))
		}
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
	var isPresentationPrepared: Bool {
		model.prepared && (!configuration.prewarmsSession || initialPreparationFinished)
	}
	public private(set) var pendingReview: SBJAIReview?

	/// Prepare model resources. When explicitly configured, also prepare static
	/// registration and prewarm the compatible session before user input.
	public func prepare() async throws {
		preparationWaiters += 1
		refreshActivity()
		defer {
			preparationWaiters -= 1
			refreshActivity()
			publishAvailability()
		}
		let conversation = conversationID
		do {
			try await model.prepare()
			try Task.checkCancellation()
			guard conversationID == conversation else { throw CancellationError() }
			if configuration.prewarmsSession, operation == nil, pendingReview == nil {
				await prepareInitialSession()
				try Task.checkCancellation()
			}
		}
		catch {
			if conversationID == conversation { record(.failure, "Model preparation failed: \(String(describing: error))", turn: nil) }
			throw error
		}
	}

	/// Measure provider resources; nil means the measurement is unsupported.
	public func contextCapacity() async throws -> Int? {
		let conversation = conversationID
		do {
			let value = try await model.contextCapacity()
			recordMeasurement("contextCapacity", value: value, conversation: conversation)
			return value
		} catch {
			if conversationID == conversation { record(.failure, "Context capacity measurement failed: \(String(describing: error))", turn: nil) }
			throw error
		}
	}

	public func tokenCount(for content: String) async throws -> Int? {
		let conversation = conversationID
		do {
			let value = try await model.tokenCount(for: content)
			recordMeasurement("tokenCount", value: value, conversation: conversation)
			return value
		} catch {
			if conversationID == conversation { record(.failure, "Token measurement failed: \(String(describing: error))", turn: nil) }
			throw error
		}
	}

	/// Continue the conversation; structural access is capability-gated and on demand.
	public func send(_ expression: String) async throws {
		do { try Task.checkCancellation() }
		catch { record(.turnLifecycle, "Send cancelled before admission.", turn: nil); throw error }
		guard operation == nil, pendingReview == nil else {
			record(.failure, "Send rejected before admission: operation or review in progress.", turn: nil)
			throw SBJAIError.operationInProgress
		}
		let id = UUID()
		operation = id
		provisionalText = nil
		refreshActivity()
		appendMessage(role: .user, text: expression)
		recordContent(.userInput, "", contents: [.init(name: "", text: expression)], turn: id, exchange: nil)
		progress = .preparingModel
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
			recordContent(.assistantOutput, "Completed assistant message ID: \(message.id)",
				contents: [.init(name: "Response", text: text)], turn: id, exchange: nil)
			pendingReview = bridge?.pendingReview
			if let pendingReview { publish(.reviewRequested(pendingReview)) }
		} catch {
			if operation == id {
				bridge?.discardProposal()
				session.invalidate()
				record(.failure, "Turn failed at \(String(describing: progress)): \(String(describing: error))", turn: id)
				let code: SBJAssistantDiagnosticEvent.Code
				if error is CancellationError { code = .requestCancelled }
				else if error as? SBJAIError == .contextLimit { code = .contextLimited }
				else if error as? SBJAIError == .communicationLimit { code = .communicationLimited }
				else { code = .requestFailed }
				diagnostics.record(code, turnID: id)
				if !Task.isCancelled { presentError(error) }
			}
			throw error
		}
	}

	private func checkCurrent(_ id: UUID) throws {
		try Task.checkCancellation()
		guard operation == id else { throw CancellationError() }
	}

	/// Construct the bridge once per conversation. Registration uses only
	/// static declarations; capabilities check the host's current connection.
	private func communicationBridge() -> SBJCommunicationBridge<Root>? {
		guard model.supportsStructuralTools, let type = host.schemaType else { return nil }
		if let bridge { return bridge }
		let connected = SBJCommunicationBridge(type: type, host: host, configuration: configuration, commandLifecycle: commandLifecycle)
		bridge = connected
		return connected
	}

	private func textRegistration(policy: SBJCommunicationResourcePolicy, audit: SBJPreparationAudit) async throws -> SBJCommunicationPlan {
		if let preparedTextRegistration, preparedTextRegistration.capacity == policy.capacity,
		   policy.fitsInitial(overhead: preparedTextRegistration.overheadTokens, initialContextBytes: 0, automatic: false, schema: nil) {
			audit.record(.registrationCandidate, "Reusing measured text registration plan.")
			audit.recordBudget(policy: policy, overhead: preparedTextRegistration.overheadTokens, bytes: 0, automatic: false, schema: nil)
			return preparedTextRegistration
		}
		let capabilities: SBJAIInstructions.Capabilities = []
		let instructions = SBJAIInstructions(context: .init(capabilities: capabilities,
			domainInstructions: configuration.domainInstructions, enablesNaturalConversation: configuration.enablesNaturalConversation,
			verbosity: configuration.verbosity, knowledgeGuidance: nil, encodingGuidance: nil, strategyGuidance: nil, dataDefinition: nil))
		let identity = SBJSessionIdentity(configuration: .init(instructions: instructions.text, tools: [], streamsResponses: configuration.streamsResponses,
			maximumResponseTokens: policy.limits.maximumResponseTokens), capabilities: capabilities, catalogNamespace: nil, initialContextIdentity: nil)
		let registrationAuditID = audit.recordRegistration(identity.configuration, instructions: instructions, initialContext: nil)
		audit.flush("Registration size")
		let overhead = try await audit.measureRegistration(identity.configuration, model: model)
		audit.flush("Native registration")
		try await audit.measureInstructions(instructions, model: model)
		audit.flush("Instruction contributions")
		try Task.checkCancellation()
		guard audit.recordBudget(policy: policy, overhead: overhead, bytes: 0, automatic: false, schema: nil) else {
			audit.record(.resourceLimit, "Registration context limit; no session or inference was attempted.")
			throw SBJAIError.contextLimit
		}
		return .init(identity: identity, registrationAuditID: registrationAuditID, schema: .discovery,
					 dataDefinitionBytes: 0, overheadTokens: overhead, capacity: policy.capacity)
	}

	private func prepareInitialSession() async {
		if let initialPreparation {
			await initialPreparation.value
			return
		}
		guard !initialPreparationFinished, !Task.isCancelled, operation == nil else { return }
		let id = UUID(), conversation = conversationID
		initialPreparationID = id
		let task = Task { @MainActor [weak self] in
			guard let self else { return }
			defer {
				if self.initialPreparationID == id {
					self.initialPreparationID = nil
					self.initialPreparation = nil
					self.initialPreparationFinished = true
				}
			}
			@MainActor func current() throws {
				try Task.checkCancellation()
				guard self.initialPreparationID == id, self.conversationID == conversation else { throw CancellationError() }
			}
			let audit = SBJPreparationAudit(sink: { [weak self] kind, payload, contents in
				guard let self, self.initialPreparationID == id, self.conversationID == conversation else { return nil }
				return self.recordContent(kind, payload, contents: contents, turn: nil, exchange: id)
			})
			defer {
				audit.flush("Initial session preparation resources")
				self.activeAudits.removeAll { $0 === audit }
			}
			do {
				try current()
				self.activeAudits.append(audit)
				audit.recordContent(.requestedConfiguration, name: "Requested configuration", text: self.configuration.auditSelectionDescription)
				audit.record(.modelPreparation, "Preparing initial session before user input.")
				let capacity = try await audit.measure("contextCapacity") { try await self.model.contextCapacity().flatMap { $0 > 0 ? $0 : nil } }
				try current()
				// No user prompt exists yet. Reserve for the initial registration;
				// the actual prompt is measured and admitted again on send.
				let policy = SBJCommunicationResourcePolicy(capacity: capacity, promptTokens: 0, configuration: self.configuration)
				let plan: SBJCommunicationPlan
				if let connected = self.communicationBridge() {
					plan = try await connected.plan(capabilities: connected.capabilities(), policy: policy,
													model: self.model, recovering: false, audit: audit)
				} else {
					plan = try await self.textRegistration(policy: policy, audit: audit)
					try current()
					self.preparedTextRegistration = plan
				}
				try current()
				try await self.session.prepare(identity: plan.identity, observeLifecycle: { audit.record(.sessionLifecycle, $0) })
				try current()
				if let registration = plan.registrationAuditID {
					audit.record(.sessionConfiguration, "Prewarmed session uses prepared registration: audit event \(registration.uuidString)")
				}
				audit.record(.modelPreparation, "Initial session prewarm requested; awaiting user input.")
			} catch is CancellationError {
				// Invalidated work must not publish or install a replacement session.
			} catch {
				guard self.initialPreparationID == id, self.conversationID == conversation else { return }
				// This is speculative preparation, not a failed user request.
				// The ordinary send path remains authoritative and may retry.
				audit.record(.failure, "Initial session preparation unavailable: \(String(describing: error)). Will prepare on demand.")
			}
		}
		initialPreparation = task
		await task.value
	}

	private func cancelInitialPreparation() {
		guard let initialPreparation else { return }
		for audit in activeAudits { audit.flush("Interrupted initial session preparation") }
		initialPreparationID = nil
		self.initialPreparation = nil
		initialPreparation.cancel()
		session.invalidate()
	}

	private func communicate(
		expression: String,
		turn id: UUID,
		history: [SBJAIModelInput.Message]
	) async throws -> SBJAIModelOutput {
		// Direct clients may send while the presentation is still warming.
		// Share the in-flight attempt; the existing turn watchdog can cancel it.
		if let initialPreparation { await initialPreparation.value }
		try checkCurrent(id)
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
		audit.recordContent(.requestedConfiguration, name: "Requested configuration", text: configuration.auditSelectionDescription)
		audit.record(.modelPreparation, "Preparing inference model.")
		try await model.prepare()
		try checkCurrent(id)
		progress = .preparingContext
		audit.record(.modelPreparation, "Inference model prepared; measuring context capacity.")
		let capacity = try await audit.measure("contextCapacity") { try await model.contextCapacity().flatMap { $0 > 0 ? $0 : nil } }
		audit.flush("Capacity")
		audit.record(.modelPreparation, "Measuring user prompt tokens.")
		let currentPrompt = context.isEmpty ? expression : input.auditDescription
		// Provider measurements remain unknown when unsupported or invalid.
		let promptTokens = try await audit.measure("userPromptTokens") { try await model.tokenCount(for: currentPrompt).flatMap { $0 >= 0 ? $0 : nil } }
		try checkCurrent(id)
		audit.flush("Model resources")
		let policy = SBJCommunicationResourcePolicy(
			capacity: capacity,
			promptTokens: promptTokens,
			configuration: configuration
		)
		// Providers remain text-only unless they explicitly implement the
		// registration/continuation contract. Do not read an unconnected host.
		guard let connected = communicationBridge() else {
			let plan = try await textRegistration(policy: policy, audit: audit)
			try checkCurrent(id)
			let identity = plan.identity
			let registrationAuditID = plan.registrationAuditID
			let occupied = session.needsHistoryRestoration ? nil : try await measuredOccupancy(for: identity, turn: id)
			if !session.needsHistoryRestoration && policy.shouldReplace(occupied: occupied, exchanges: session.completedExchanges) {
				session.invalidate()
				record(.sessionLifecycle, "Replaced text session before context exhaustion.", turn: id)
			}
			for attempt in 0..<2 {
				try checkCurrent(id)
				progress = .preparingContext
				let reused = !session.requiresHistoryRestoration(for: identity)
				let restored = reused ? [] : try projectHistory(history, maximumTurns: attempt == 0 ? policy.limits.maximumHistoryTurns : 0, turn: id)
				let includesHistory = restored.contains { if case .historicalTurn = $0 { return true }; return false }
				var inferenceStarted = false
				do {
					return try await respondUsingSession(input: input, identity: identity, registrationAuditID: registrationAuditID, history: restored, turn: id, bridgeTurn: nil,
												  inferenceStarted: { inferenceStarted = true })
				} catch SBJAIError.contextLimit {
					try checkCurrent(id)
					guard attempt == 0, inferenceStarted, reused || includesHistory else {
						record(.resourceLimit, "Text-only context limit; no retry with identical fresh context.", turn: id)
						throw SBJAIError.contextLimit
					}
					if !session.needsHistoryRestoration { session.invalidate() }
					record(.resourceLimit, "Text-only context limit; retrying once with minimal history.", turn: id)
				}
			}
			throw SBJAIError.contextLimit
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
				audit.record(.failure, "Registration preparation failed: \(String(describing: error)). No retry of rejected registration.")
				throw error
			}
			try checkCurrent(id)
			var reused = false
			var includesHistory = false
			var inferenceStarted = false
			do {
				record(.disclosurePolicy, "Requested schema: \(configuration.knowledgeIntegration.schema); effective: \(plan.schema)", turn: id)
				audit.metric("registrationAndInitialSchemaTokens", plan.overheadTokens)
				let occupied = session.needsHistoryRestoration ? nil : try await measuredOccupancy(for: plan.identity, turn: id)
				audit.metric("transcriptTokensBeforeTurn", occupied)
				if !session.needsHistoryRestoration && policy.shouldReplace(occupied: occupied, exchanges: session.completedExchanges) {
					session.invalidate()
					record(.sessionLifecycle, "Replaced session before context exhaustion (measured or bounded unmeasured exchanges).", turn: id)
				}
				let restored: [SBJAIModelInput.Message]
				reused = !session.requiresHistoryRestoration(for: plan.identity)
				if !reused {
					audit.record(.history, "Selecting completed history for session restoration.")
					do {
						restored = try projectHistory(history, maximumTurns: dropRestoredHistory ? 0 : policy.limits.maximumHistoryTurns, turn: id)
					} catch {
						audit.record(.failure, "History projection failed: \(String(describing: error))")
						throw error
					}
				} else { restored = [] }
				includesHistory = restored.contains { if case .historicalTurn = $0 { return true }; return false }
				try checkCurrent(id)
				audit.flush("Turn context")
				let exchange = SBJBridgeTurn(bridge: connected, capabilities: capabilities, policy: policy,
					requestSynthesis: { [weak self] in
						guard let self, self.operation == id else { return }
						self.session.restrictToolsToSynthesis()
					}, journal: { [weak self] kind, payload, exchange, toolName in
						guard let self, self.operation == id else { return }
						self.record(kind, payload, turn: id, exchange: exchange, toolName: toolName)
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
				activeBridgeTurn = exchange
				defer {
					exchange.finish()
					if activeBridgeTurn === exchange { activeBridgeTurn = nil }
				}
				return try await respondUsingSession(input: input, identity: plan.identity, registrationAuditID: plan.registrationAuditID, history: restored, turn: id, bridgeTurn: exchange,
											  inferenceStarted: { inferenceStarted = true })
			} catch SBJAIError.contextLimit {
				audit.flush("Incomplete turn context preparation")
				try checkCurrent(id)
				let smallerDisclosure = configuration.knowledgeIntegration.schema == .automatic && plan.schema != .discovery
				guard attempt == 0, permitsRetry, connected.capabilities().intersection([.mutations, .commands]).isEmpty,
					  (inferenceStarted && (reused || includesHistory)) || smallerDisclosure else {
					record(.resourceLimit, "Context limit; no safe retry with a reduced context (or retry already used).", turn: id)
					throw SBJAIError.contextLimit
				}
				// Reused sessions can discard their transcript and restore bounded
				// completed turns. A fresh session can only progress by reducing
				// its actual restored history or automatic static disclosure.
				dropRestoredHistory = session.needsHistoryRestoration || (inferenceStarted && !reused && includesHistory)
				if !session.needsHistoryRestoration { session.invalidate() }
				record(.resourceLimit, "Context limit reached; retrying once with reduced context. reusedTranscript=\(reused), reduceRestoredHistory=\(dropRestoredHistory), reduceAutomaticDisclosure=\(smallerDisclosure)", turn: id)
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
			record(.failure, "Session occupancy measurement failed: \(String(describing: error))", turn: id)
			return nil
		}
	}

	/// Select a bounded contiguous suffix of completed application turns for
	/// restoration only. Native transcript entries retain role boundaries.
	/// Do not estimate native occupancy from a fabricated flat prompt.
	private func projectHistory(
		_ history: [SBJAIModelInput.Message],
		maximumTurns: Int,
		turn id: UUID
	) throws -> [SBJAIModelInput.Message] {
		try checkCurrent(id)
		var selected: [(message: SBJAIModelInput.Message, bytes: Int)] = []
		var bytes = 0
		let maximumBytes = configuration.resourceLimits.maximumHistoryBytes
		for message in history.reversed() {
			guard case .historicalTurn(let user, let answer) = message else { continue }
			let length = user.utf8.count + answer.utf8.count
			guard selected.count < maximumTurns, length <= maximumBytes - bytes else { break }
			selected.append((message, length))
			bytes += length
		}
		if selected.count == history.count { return selected.reversed().map { $0.message } }
		// Preserve the omission notice and whole-turn transport bounds.
		while true {
			let notice = "Earlier conversation omitted (\(history.count - selected.count) completed turns). Ask the User if missing context matters; obtain current structural evidence when available."
			if notice.utf8.count <= maximumBytes - bytes {
				record(.history, notice, turn: id)
				return [.context(notice)] + selected.reversed().map { $0.message }
			}
			guard let removed = selected.popLast() else { throw SBJAIError.contextLimit }
			bytes -= removed.bytes
		}
	}

	private func respondUsingSession(
		input: SBJAIModelInput,
		identity: SBJSessionIdentity,
		registrationAuditID: UUID?,
		history: [SBJAIModelInput.Message],
		turn id: UUID,
		bridgeTurn: SBJBridgeTurn<Root>?,
		inferenceStarted: @MainActor () -> Void
	) async throws -> SBJAIModelOutput {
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
		let output = try await session.respond(to: input, identity: identity, history: history, observe: { [weak self] delivered, restoresHistory in
			guard let self, self.operation == id else { return }
			inferenceStarted()
			self.initialPreparationFinished = true
			if restoresHistory {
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
				self.record(.providerLifecycle, payload, turn: id, exchange: exchange)
			case .diagnostic(let kind, let payload, let toolName):
				// Optional model metadata is not needed for execution or accounting.
				guard kind != .toolMetadata || self.configuration.recordsToolMetadata else { return }
				exchangeAudit.flush("Inference resources")
				let category: SBJAIAudit.Event.Kind
				switch kind {
				case .measurement: category = .providerMeasurement
				case .inference: category = .providerInference
				case .toolCall: category = .providerToolCall
				case .toolMetadata: category = .providerToolMetadata
				case .toolOutput: category = .providerToolOutput
				case .reasoning: category = .providerReasoning
				case .failure: category = .failure
				}
				self.record(category, payload, turn: id, exchange: exchange, toolName: toolName)
			case .submittedPayload(let payload):
				self.recordContent(.providerInput, "", contents: [.init(name: "", text: payload)], turn: id, exchange: exchange)
			case .submittedPrompt(let parts):
			let summary = "Native text prompt."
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
			case .rejectedToolCall(let callbackID, let name, let argumentBytes, let reason, let evidence):
				self.record(.toolRejection, "Tool: \(name)\nAdapter callback ID: \(callbackID)\nStage: native argument decoding\nArgument bytes: \(argumentBytes)\nReason: \(reason)", turn: id, exchange: callbackID, toolName: name)
				self.record(.encodedEvidence, evidence, turn: id, exchange: callbackID, toolName: name)
			case .resourceMeasurement(let name, let value): exchangeAudit.metric(name, value)
			}
		}, observeLifecycle: { [weak self] payload in
			guard let self, self.operation == id else { return }
			self.record(.sessionLifecycle, payload, turn: id, exchange: exchange)
		}, executeTool: { [weak self] call in
			guard let bridgeTurn else {
				if let self, self.operation == id {
					self.record(.toolRejection, "Tool: \(call.name)\nCall ID: \(call.id)\nStage: admission\nReason: No active structural bridge.", turn: id, exchange: UUID(), toolName: call.name)
				}
				throw SBJAIError.unsupportedModelInput
			}
			return try await bridgeTurn.execute(call)
		})
		try checkCurrent(id)
		try bridgeTurn?.checkActive()
		provisionalText = nil
		exchangeAudit.flush("Inference resources")
		recordContent(.modelOutput, "", contents: [.init(name: "", text: output.auditDescription)], turn: id, exchange: exchange)
		return output
	}

	public func review(_ id: UUID, decision: SBJAIReviewDecision) async throws {
		do { try Task.checkCancellation() }
		catch { record(.review, "Review \(id) cancelled before admission.", turn: nil); throw error }
		guard operation == nil, pendingReview?.id == id, let bridge else {
			record(.review, "Review \(id) rejected before admission: operation in progress or review unavailable.", turn: nil)
			throw SBJAIError.operationInProgress
		}
		defer { pendingReview = nil; refreshActivity(); session.invalidate() }
		record(.review, "Review \(id): \(decision)", turn: nil)
		do {
			let receipt = try await bridge.resolveReview(id, decision: decision)
			record(.execution, receipt.description, turn: nil)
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
			record(.review, "Completed host review message ID: \(message.id); review ID: \(id)", turn: nil)
			completedHistory.append(.historicalTurn(user: "Review outcome", assistant: text))
		} catch {
			record(.execution, String(describing: error), turn: nil)
			diagnostics.record(.reviewFailed, turnID: nil)
			publish(.reviewResolved(id, .failed(String(describing: error))))
			presentError(error)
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
		record(.hostLifecycle, "Host document synchronized; runtime evidence invalidated.", turn: nil)
	}

	/// Ends the caller's turn promptly even if the provider does not cooperate
	/// with cancellation. Late results cannot enter the replacement session.
	private func abortTurn(_ id: UUID, error: Error) {
		guard operation == id else { return }
		for audit in activeAudits { audit.flush("Interrupted inference resources") }
		activeAudits.removeAll(keepingCapacity: true)
		let timedOut = (error as? SBJAIError) == .turnTimeout
		record(.turnLifecycle, timedOut ? "Inference timed out; invalidating session." : "Inference cancelled", turn: id)
		diagnostics.record(timedOut ? .communicationLimited : .requestCancelled, turnID: id)
		turnWatchdog?.cancel()
		turnWatchdog = nil
		responseTask?.cancel()
		responseTask = nil
		activeBridgeTurn?.finish()
		activeBridgeTurn = nil
		operation = nil
		session.invalidate()
		cancelInitialPreparation()
		model.cancelPreparation()
		bridge?.discardProposal()
		pendingReview = nil
		provisionalText = nil
		progress = nil
		let completion = turnCompletion
		turnCompletion = nil
		if timedOut { presentError(error) }
		refreshActivity()
		publishAvailability()
		completion?.finish(.failure(error))
	}

	/// Cancel inference and invalidate uncertain session history.
	public func cancel() {
		if let id = operation { abortTurn(id, error: CancellationError()) }
		cancelInitialPreparation()
		if let pendingReview {
			record(.review, "Review \(pendingReview.id) invalidated by cancellation.", turn: nil)
			diagnostics.record(.proposalInvalidated, turnID: nil)
		}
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
		preparedTextRegistration = nil
		initialPreparationFinished = false
		conversationID = UUID()
		record(.turnLifecycle, "Conversation reset", turn: nil)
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
		record(.failure, "Host or presentation failure: \(String(describing: error))", turn: nil)
		presentError(error)
	}

	private func presentError(_ error: Error) {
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

	private func recordMeasurement(
		_ name: String,
		value: Int?,
		conversation: UUID
	) {
		journal.append(.init(id: UUID(), conversationID: conversation, turnID: nil,
							 exchangeID: nil, timestamp: Date(), kind: .resourceMeasurement,
							 payload: "\(name): \(value.map(String.init) ?? "unknown")"))
	}

	private func record(
		_ kind: SBJAIAudit.Event.Kind,
		_ payload: String,
		turn: UUID?,
		exchange: UUID? = nil,
		toolName: String? = nil
	) {
		if kind == .resourceMeasurement {
			recordContent(kind, payload, contents: [], turn: turn, exchange: exchange)
		} else {
			recordContent(kind, "", contents: [.init(name: "", text: payload)], turn: turn, exchange: exchange, toolName: toolName)
		}
	}

	@discardableResult
	private func recordContent(
		_ kind: SBJAIAudit.Event.Kind,
		_ summary: String,
		contents: [SBJAuditContent],
		turn: UUID?,
		exchange: UUID?,
		toolName: String? = nil
	) -> UUID {
		let id = UUID()
		let payload = auditContentIndex.render(summary, contents: contents, eventID: id)
		let chatReferences: [SBJAIAudit.ChatContentReference]?
		switch kind {
		case .userInput, .assistantOutput, .providerProvisionalOutput:
			chatReferences = auditContentIndex.chatReferences(for: contents)
		default: chatReferences = nil
		}
		let event = SBJAIAudit.Event(id: id, conversationID: conversationID, turnID: turn,
									 exchangeID: exchange, timestamp: Date(), kind: kind, payload: payload,
									 toolName: toolName, chatContentReferences: chatReferences)
		event.append(to: &journal)
		return id
	}
}
