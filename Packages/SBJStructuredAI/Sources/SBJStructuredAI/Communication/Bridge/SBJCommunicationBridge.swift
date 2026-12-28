import Foundation
import SBJStructure
import SBJStructuredSemantics

/// A measured static plan and its session identity. Never contains live values.
struct SBJCommunicationPlan {
	let identity: SBJSessionIdentity
	let registrationAuditID: UUID?
	let schema: SBJAIInitialSchema
	let dataDefinitionBytes: Int
	let overheadTokens: Int?
	let capacity: Int?
}

/// Canonical DSL dispatch, static projection and provider-neutral tool adaptation.
/// The bridge owns communication policy, not domain data or semantic intent.
@MainActor
final class SBJCommunicationBridge<Root> {
	private let configuration: SBJAIConfiguration
	private let host: SBJAIHost<Root>
	var usesProspectiveTransactions: Bool { host.usesProspectiveTransactions }
	private let source: SBJSchemaActor
	private let runtime: SBJRuntimeSchemaActor<Root>
	private let projection: SBJStaticSchemaProjection
	private let knowledge: SBJKnowledgeIntegrationStrategy
	private var cachedPlan: SBJCommunicationPlan?

	convenience init(
		type: Root.Type,
		host: SBJAIHost<Root>,
		configuration: SBJAIConfiguration
	) {
		self.init(type: type, host: host, configuration: configuration, commandLifecycle: SBJCommandLifecycle())
	}

	init(
		type: Root.Type,
		host: SBJAIHost<Root>,
		configuration: SBJAIConfiguration,
		commandLifecycle: SBJCommandLifecycle
	) {
		self.configuration = configuration
		self.host = host
		let source = SBJSchemaActor(
			type: type,
			options: .all,
			maximumDepth: 64,
			traversalOrder: configuration.traversalOrder
		)
		self.source = source
		runtime = SBJRuntimeSchemaActor(source: source, host: host, commandLifecycle: commandLifecycle)
		projection = SBJStaticSchemaProjection(source: source)
		knowledge = SBJKnowledgeIntegrationStrategy(configuration: configuration.knowledgeIntegration)
	}

	var pendingReview: SBJAIReview? { runtime.pendingReview }
	func discardProposal() { runtime.discardProposal() }
	func invalidateRuntime() {
		runtime.invalidateRuntime()
		// The static catalog and its projection remain valid for this root type.
	}
	func resolveReview(_ id: UUID, decision: SBJAIReviewDecision) async throws -> SBJSchemaExecutionReceipt { try await runtime.resolveReview(id, decision: decision) }

	func capabilities() -> SBJAIInstructions.Capabilities {
		let connected: SBJAIInstructions.Capabilities
		switch configuration.toolScope {
		case .resolution: connected = [.staticDiscovery, .runtimeSelection]
		case .readOnly: connected = [.staticDiscovery, .runtimeSelection, .runtimeReads]
		case .full: connected = [.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations, .commands]
		}
		var available = SBJConnectedCapabilities(host: host, connected: connected).available
		if available.contains(.commands),
		   !source.catalog.methods.contains(where: { $0.definition.effect == .externalCommand &&
			   !$0.definition.isMutating && host.permitsCommand($0) }) {
			available.remove(.commands)
		}
		return available
	}

	func plan(
		capabilities: SBJAIInstructions.Capabilities,
		policy: SBJCommunicationResourcePolicy,
		model: SBJModelLifecycle,
		recovering: Bool,
		audit: SBJPreparationAudit
	) async throws -> SBJCommunicationPlan {
		if !recovering, let cachedPlan, cachedPlan.identity.capabilities == capabilities,
		   cachedPlan.capacity == policy.capacity,
		   policy.fitsInitial(overhead: cachedPlan.overheadTokens, initialContextBytes: cachedPlan.dataDefinitionBytes, automatic: knowledge.automatic, schema: cachedPlan.schema) {
			audit.record(.registrationCandidate, "Reusing measured static registration plan: \(cachedPlan.schema).")
			audit.record(.resourceMeasurement, "Reused registration: schema=\(cachedPlan.schema)")
			audit.recordBudget(policy: policy, overhead: cachedPlan.overheadTokens, bytes: cachedPlan.dataDefinitionBytes,
							   automatic: knowledge.automatic, schema: cachedPlan.schema)
			return cachedPlan
		}
		let pathTools = SBJPathTool.available(capabilities: capabilities, prospective: host.usesProspectiveTransactions)
		let automatic = knowledge.automatic
		let schemas = knowledge.candidates(recovering: recovering)
		let root = source.staticRecords.first { $0.declaration.path.isEmpty }

		func make(_ schema: SBJAIInitialSchema) async throws -> SBJCommunicationPlan {
			defer { audit.flush("Incomplete registration preparation") }
			audit.record(.disclosurePolicy, "Preparing registration candidate: schema=\(schema); communication=native")
			audit.record(.resourceMeasurement, "Registration candidate: schema=\(schema); communication=native")
			let encoder = try SBJStructuralEncoder(context: .init(nomenclature: .essential, maximumUTF8Bytes: policy.limits.maximumStaticEncodingBytes))
			let definition = knowledge.definition(schema: schema, projection: projection)
			audit.metric("dataDefinitionTermCount", definition?.termCount ?? 0)
			let definitionEvidence = try definition.map { try encoder.encode($0) }
			let dataDefinition = definition.flatMap { declared in
				definitionEvidence.map { knowledge.definitionContribution(declared, encoded: $0) }
			}
			let instructions = pathInstructions(
				capabilities: capabilities,
				knowledgeGuidance: knowledge.pathGuidance(
					capabilities: capabilities,
					rootName: root?.declaration.primaryName,
					hasDataDefinition: dataDefinition != nil
				),
				encodingGuidance: encoder.instructions,
				dataDefinition: dataDefinition
			)
			let registration = SBJAIProviderSessionConfiguration(
				instructions: instructions.text,
				tools: pathTools.map(\.definition),
				streamsResponses: configuration.streamsResponses,
				maximumResponseTokens: policy.limits.maximumResponseTokens
			)
			let registrationAuditID = audit.recordRegistration(registration, instructions: instructions, initialContext: nil)
			audit.flush("Static disclosure and registration size")
			let registrationTokens = try await audit.measureRegistration(registration, model: model)
			audit.flush("Native registration")
			try await audit.measureInstructions(instructions, model: model)
			audit.flush("Instruction contributions")
			if let definitionEvidence {
				let count = try await audit.measure("dataDefinitionTokens") { try await model.tokenCount(for: definitionEvidence.text) }
				if count == nil { audit.metric("dataDefinitionUTF8Bytes", definitionEvidence.utf8Bytes) }
			} else { audit.metric("dataDefinitionTokens", 0) }
			// Vocabulary is already part of the measured native registration.
			audit.metric("initialContextTokens", 0)
			audit.metric("registrationAndInitialSchemaTokens", registrationTokens)
			audit.flush("DataDefinition and registration tokens")
			return .init(identity: .init(configuration: registration, capabilities: capabilities, catalogNamespace: source.namespace, initialContextIdentity: nil),
						 registrationAuditID: registrationAuditID, schema: schema,
						 dataDefinitionBytes: definitionEvidence?.utf8Bytes ?? 0,
						 overheadTokens: registrationTokens, capacity: policy.capacity)
		}

		for schema in schemas {
			let candidate: SBJCommunicationPlan
			do { candidate = try await make(schema) }
			catch SBJEncodingError.resourceLimit {
				audit.record(.disclosurePolicy, "Registration candidate \(schema) rejected by static encoding byte limit (\(policy.limits.maximumStaticEncodingBytes)).")
				if automatic { continue }
				throw SBJAIError.contextLimit
			}
			if !audit.recordBudget(policy: policy, overhead: candidate.overheadTokens, bytes: candidate.dataDefinitionBytes, automatic: automatic, schema: schema) { continue }

			try Task.checkCancellation()
			cachedPlan = candidate
			return candidate
		}
		audit.record(.resourceLimit, "Registration context limit: no permitted initial disclosure candidate fits the resource policy. No session or inference was attempted.")
		throw SBJAIError.contextLimit
	}


	private func pathInstructions(
		capabilities: SBJAIInstructions.Capabilities,
		knowledgeGuidance: String?,
		encodingGuidance: String?,
		dataDefinition: String?
	) -> SBJAIInstructions {
		SBJPathCommunicationInstructions(context: .init(capabilities: capabilities,
			domainInstructions: configuration.domainInstructions, enablesNaturalConversation: configuration.enablesNaturalConversation,
			verbosity: configuration.verbosity, knowledgeGuidance: knowledgeGuidance, encodingGuidance: encodingGuidance,
			dataDefinition: dataDefinition, prospectiveAutomatic: host.usesProspectiveTransactions)).instructions
	}

	/// Canonical typed boundary for resolved-path providers. Native registration
	/// and per-turn resource/audit dispatch are separate from this execution API.
	func respond(toPath request: SBJPathRequest, runtimeSelection: Bool, discloseCommands: Bool = false) async -> SBJPathResponse {
		if !runtimeSelection { return source.respond(toPath: request) }
		return await runtime.respond(toPath: request, discloseCommands: discloseCommands)
	}

	func resolvePathReview(_ id: UUID, decision: SBJAIReviewDecision) async -> SBJPathResponse {
		await runtime.resolvePathReview(id, decision: decision)
	}


}

/// A bounded deterministic execution boundary for native callbacks.
/// Apple owns inference, while the actor boundary protects shared resources and effects.
@MainActor
final class SBJBridgeTurn<Root> {
	typealias Journal = @MainActor (SBJAIAudit.Event.Kind, String, UUID, String) -> Void
	private let bridge: SBJCommunicationBridge<Root>
	private let capabilities: SBJAIInstructions.Capabilities
	private let policy: SBJCommunicationResourcePolicy
	private let journal: Journal
	private let reportProgress: @MainActor (SBJAssistantProgress) -> Void
	private let reportFailure: @MainActor (SBJSchemaFailure) -> Void
	private let requestSynthesis: @MainActor () -> Void
	private var remainingBytes: Int
	private var remainingArgumentBytes: Int
	private var calls = 0
	private var callIDs: Set<String> = []
	private var repeated: [(name: String, request: SBJPathRequest, response: SBJPathResponse, count: Int)] = []
	private let executionGate: SBJExecutionGate
	private var outstandingEffect: (name: String, exchange: UUID)?

	init(
		bridge: SBJCommunicationBridge<Root>,
		capabilities: SBJAIInstructions.Capabilities,
		policy: SBJCommunicationResourcePolicy,
		requestSynthesis: @escaping @MainActor () -> Void,
		journal: @escaping Journal,
		isCurrent: @escaping @MainActor () -> Bool,
		reportProgress: @escaping @MainActor (SBJAssistantProgress) -> Void,
		reportFailure: @escaping @MainActor (SBJSchemaFailure) -> Void
	) {
		self.bridge = bridge; self.capabilities = capabilities; self.policy = policy
		self.requestSynthesis = requestSynthesis; remainingBytes = policy.limits.maximumTurnEvidenceBytes
		remainingArgumentBytes = policy.limits.maximumTurnArgumentBytes
		self.journal = journal; self.executionGate = SBJExecutionGate(isCurrent: isCurrent); self.reportProgress = reportProgress; self.reportFailure = reportFailure
	}

	func finish() {
		if let effect = outstandingEffect {
			journal(.failure, "Effect-capable actor request still outstanding at turn closure: \(effect.name). Outcome not observed by this turn; cancellation does not establish that no effect occurred.", effect.exchange, effect.name)
			outstandingEffect = nil
		}
		executionGate.finish()
	}
	func checkActive() throws { try executionGate.checkActive() }

	/// Apple can call one tool repeatedly or different tools concurrently.
	/// Main-actor isolation is reentrant at await; reserve bounded admission
	/// synchronously, then serialize shared evidence accounting and actor
	/// execution. No legitimate callback is rejected solely for overlapping
	/// another. Cancellation and invalidation must wake waiting callbacks.
	/// Arrival order is not a model-specified effect order: dependent or
	/// atomic transformations must still arrive as one ordered request.
	/// https://developer.apple.com/documentation/foundationmodels/tool/call(arguments:)
	func execute(_ call: SBJAIToolCall) async throws -> SBJPathResponse {
		let exchange = UUID()
		func reject(_ reason: String) {
			journal(.toolRejection, "Tool: \(call.name)\nCall ID: \(call.id)\nStage: admission\nReason: \(reason)", exchange, call.name)
		}
		do { try checkActive() }
		catch { reject("Inactive before admission: \(String(describing: error))"); throw error }
		guard calls < policy.limits.maximumToolCalls else {
			reject("Tool call limit reached (\(calls)/\(policy.limits.maximumToolCalls)).")
			throw SBJAIError.communicationLimit
		}
		guard callIDs.insert(call.id).inserted else {
			reject("Duplicate call ID.")
			throw SBJAIError.communicationLimit
		}
		calls += 1
		let argumentBytes = max(call.argumentDescription.utf8.count, String(reflecting: call.request).utf8.count)
		guard argumentBytes <= policy.limits.maximumArgumentBytes, argumentBytes <= remainingArgumentBytes else {
			reject("Argument byte limit: attempted \(argumentBytes), per-call limit \(policy.limits.maximumArgumentBytes), remaining turn bytes \(remainingArgumentBytes).")
			throw SBJAIError.communicationLimit
		}
		remainingArgumentBytes -= argumentBytes
		do { try await executionGate.acquire() }
		catch { reject("Execution gate acquisition failed: \(String(describing: error))"); throw error }
		defer { executionGate.release() }
		// Cancellation can race with the handoff; release the acquired slot
		// even if this check throws, without dispatching to the actor.
		do { try checkActive() }
		catch { reject("Inactive at execution gate handoff: \(String(describing: error))"); throw error }
		journal(.toolRequest, "Tool: \(call.name)\nCall ID: \(call.id)\nArguments:\n\(call.auditArgumentDescription)", exchange, call.name)
		return try await executePath(call, exchange: exchange)
	}

	private func executePath(
		_ call: SBJAIToolCall,
		exchange: UUID
	) async throws -> SBJPathResponse {
		var response: SBJPathResponse
		do {
			guard let tool = SBJPathTool(rawValue: call.name),
				  SBJPathTool.available(capabilities: capabilities, prospective: bridge.usesProspectiveTransactions).contains(tool) else {
				throw SBJSchemaFailure.unauthorized
			}
			switch tool {
			case .resolve: reportProgress(.resolving)
			case .describe: reportProgress(.describing)
			case .read: reportProgress(.reading)
			case .write, .transform, .invoke: reportProgress(.preparingChange)
			}
			try tool.validate(call.request)
			let request = call.request
			journal(.actorRequest, request.auditDescription, exchange, call.name)
			if [.write, .transform, .invoke].contains(tool) {
				outstandingEffect = (call.name, exchange)
			}
			response = await bridge.respond(toPath: request, runtimeSelection: capabilities.contains(.runtimeSelection),
													discloseCommands: capabilities.contains(.commands))
			outstandingEffect = nil
			journal(.actorResponse, response.description, exchange, call.name)
		} catch SBJSchemaFailure.unauthorized {
			journal(.toolRejection, "Tool not available in the active tool scope.", exchange, call.name)
			response = .failure(.init(path: nil, reason: .unauthorized))
		} catch SBJSchemaFailure.resourceLimit {
			journal(.toolRejection, "Path tool argument resource limit.", exchange, call.name)
			response = .failure(.init(path: nil, reason: .resourceLimit))
		} catch SBJSchemaFailure.invalidArgument(_, let expectedType, _) {
			journal(.toolRejection, "Invalid typed path operand.", exchange, call.name)
			response = .failure(.init(path: nil, reason: .invalidValue(expectedType: expectedType)))
		} catch {
			journal(.toolRejection, "Invalid path tool arguments: \(String(describing: error))", exchange, call.name)
			response = .failure(.init(path: nil, reason: .invalidPath))
		}
		let receipt: Bool
		switch response {
		case .transform, .write, .invoke:
			receipt = true
			journal(.execution, response.description, exchange, call.name)
		default: receipt = false
		}
		// Record an observed receipt before testing whether evidence can still
		// be delivered. Neither cancellation nor delivery failure undoes it.
		do { try checkActive() }
		catch {
			journal(.evidenceDelivery, "Evidence delivery interrupted after dispatch or validation: \(String(describing: error))", exchange, call.name)
			throw error
		}
		reportProgress(.returningEvidence)
		if case .failure(let failure) = response {
			switch failure.reason {
			case .unauthorized: reportFailure(.unauthorized)
			case .resourceLimit: reportFailure(.resourceLimit)
			default: reportFailure(.unsupportedOperation)
			}
		}
		// Account for canonical evidence independently of the inference provider.
		// The native adapter constructs GeneratedContent only for the final response.
		var payload = response.encodingNode.flow
		let evidenceBudget = min(policy.limits.maximumEvidenceBytes, remainingBytes)
		if payload.utf8.count > evidenceBudget {
			journal(.resourceLimit, "Evidence byte limit: attempted \(payload.utf8.count), per-call limit \(policy.limits.maximumEvidenceBytes), remaining turn bytes \(remainingBytes). " + (receipt ? "Execution receipt retained in audit; no evidence returned." : "Replacing response with resource-limit evidence."), exchange, call.name)
			if receipt { throw SBJAIError.executionEvidenceLimit }
			response = .failure(.init(path: nil, reason: .resourceLimit))
			payload = response.encodingNode.flow
		}
		guard payload.utf8.count <= policy.limits.maximumEvidenceBytes, payload.utf8.count <= remainingBytes else {
			journal(.resourceLimit, "Final evidence exceeds remaining budget (\(payload.utf8.count)/\(evidenceBudget) bytes); no evidence returned.", exchange, call.name)
			throw receipt ? SBJAIError.executionEvidenceLimit : SBJAIError.communicationLimit
		}
		remainingBytes -= payload.utf8.count
		// Diagnostic serialization is not native context occupancy. Apple owns
		// actual token accounting; these byte limits are independent safety bounds.
		// This detects identical returned evidence only AFTER dispatch. It
		// limits repetitive inference, not effect duplication. A repeat can be
		// legitimate after a revision change; a new native call ID is not a
		// durable idempotency key. Never rerun an effect merely to compare its
		// receipt; pre-dispatch authority/transaction and idempotency rules own
		// those decisions. Signal native synthesis before a further invocation
		// would breach the limit; retain hard admission for in-flight calls.
		// Compare typed semantics, not JSON property order or diagnostic text.
		let index = repeated.firstIndex { $0.name == call.name && $0.request == call.request }
		let previous = index.map { repeated[$0] }
		let count = previous?.response == response ? (previous?.count ?? 0) + 1 : 1
		if let index { repeated[index] = (call.name, call.request, response, count) }
		else { repeated.append((call.name, call.request, response, count)) }
		guard count <= policy.limits.maximumRepeatedExchanges else {
			journal(.resourceLimit, "Repeated evidence limit exceeded (\(count)/\(policy.limits.maximumRepeatedExchanges)) after dispatch or validation; no evidence returned.", exchange, call.name)
			throw SBJAIError.communicationLimit
		}
		let needsReviewOrUncertainEffect: Bool
		switch response {
		case .write(let result):
			if case .awaitingReview = result.outcome { needsReviewOrUncertainEffect = true }
			else if case .indeterminate = result.outcome { needsReviewOrUncertainEffect = true }
			else { needsReviewOrUncertainEffect = false }
		case .transform(let result):
			needsReviewOrUncertainEffect = result.outcome == .awaitingReview || result.outcome == .indeterminate
		case .invoke(let result):
			switch result.outcome {
			case .awaitingReview, .dispatched, .acknowledged(.indeterminate): needsReviewOrUncertainEffect = true
			default: needsReviewOrUncertainEffect = false
			}
		default: needsReviewOrUncertainEffect = false
		}
		if calls >= policy.limits.maximumToolCalls || count >= policy.limits.maximumRepeatedExchanges ||
			needsReviewOrUncertainEffect || remainingBytes == 0 || remainingArgumentBytes == 0 {
			journal(.providerInference, "Requesting native synthesis from available evidence.", exchange, call.name)
			requestSynthesis()
		}
		journal(.encodedEvidence, payload, exchange, call.name)
		journal(.resourceMeasurement, "Canonical path evidence: \(payload.utf8.count) bytes", exchange, call.name)
		journal(.evidenceDelivery, "Typed path evidence ready to return to provider.", exchange, call.name)
		reportProgress(.waitingForModel)
		return response
	}

}
