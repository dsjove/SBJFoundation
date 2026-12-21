import Foundation
import SBJStructure
import SBJStructuredSemantics

/// A measured static plan and its session identity. Never contains live values.
struct SBJCommunicationPlan {
    let identity: SBJSessionIdentity
    let registrationAuditID: UUID?
    let schema: SBJAIInitialSchema
    let nomenclature: SBJAINomenclatureDisclosure
    let schemaBytes: Int
    let dataDefinitionBytes: Int
    let initialContext: String
    var initialContextBytes: Int { initialContext.utf8.count }
    var initialDisclosureBytes: Int { initialContextBytes + dataDefinitionBytes }
    let overheadTokens: Int?
    let capacity: Int?
}

/// Canonical DSL dispatch, static projection and provider-neutral tool adaptation.
/// The bridge owns communication policy, not domain data or semantic intent.
@MainActor
final class SBJCommunicationBridge<Root> {
    private let configuration: SBJAIConfiguration
    private let host: SBJAIHost<Root>
    private let source: SBJSchemaActor
    private let runtime: SBJRuntimeSchemaActor<Root>
    private let projection: SBJStaticSchemaProjection
    private let knowledge: SBJKnowledgeIntegrationStrategy
    private var cachedPlan: SBJCommunicationPlan?

    convenience init(type: Root.Type, host: SBJAIHost<Root>, configuration: SBJAIConfiguration) {
        self.init(type: type, host: host, configuration: configuration, commandLifecycle: SBJCommandLifecycle())
    }

    init(type: Root.Type, host: SBJAIHost<Root>, configuration: SBJAIConfiguration, commandLifecycle: SBJCommandLifecycle) {
        self.configuration = configuration
        self.host = host
        let source = SBJSchemaActor(type: type, options: .all, maximumDepth: 64)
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
        case .full: connected = [.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations]
        }
        return SBJConnectedCapabilities(host: host, connected: connected).available
    }

    func plan(capabilities: SBJAIInstructions.Capabilities, policy: SBJCommunicationResourcePolicy,
              model: SBJModelLifecycle, recovering: Bool, audit: SBJPreparationAudit) async throws -> SBJCommunicationPlan {
        if !recovering, let cachedPlan, cachedPlan.identity.capabilities == capabilities,
           cachedPlan.capacity == policy.capacity,
           policy.fitsInitial(overhead: cachedPlan.overheadTokens, initialContextBytes: cachedPlan.initialDisclosureBytes, automatic: knowledge.automatic, schema: cachedPlan.schema) {
            audit.record(.lifecycle, "Reusing measured static registration plan: \(cachedPlan.schema), nomenclature: \(cachedPlan.nomenclature).")
            audit.record(.resourceMeasurement, "Reused registration: schema=\(cachedPlan.schema); nomenclature=\(cachedPlan.nomenclature)")
            audit.recordBudget(policy: policy, overhead: cachedPlan.overheadTokens, bytes: cachedPlan.initialDisclosureBytes,
                               automatic: knowledge.automatic, schema: cachedPlan.schema)
            return cachedPlan
        }
        let strategy = configuration.communication
        let pathStrategy = configuration.toolingStrategy
        let pathTools = SBJPathTool.available(strategy: pathStrategy, capabilities: capabilities)
        let essential = knowledge.nomenclature
        let automatic = knowledge.automatic
        let schemas = knowledge.candidates(recovering: recovering)
        let root = source.staticRecords.first { $0.declaration.path.isEmpty }

        func make(_ schema: SBJAIInitialSchema, _ nomenclature: SBJAINomenclatureDisclosure) async throws -> SBJCommunicationPlan {
            defer { audit.flush("Incomplete registration preparation") }
            audit.record(.disclosurePolicy, "Preparing registration candidate: schema=\(schema); nomenclature=\(nomenclature); communication=\(strategy)")
            audit.record(.resourceMeasurement, "Registration candidate: schema=\(schema); nomenclature=\(nomenclature); communication=\(strategy)")
            let encoder = try SBJStructuralEncoder(encoding: configuration.encoding, context: .init(nomenclature: nomenclature, maximumUTF8Bytes: policy.limits.maximumStaticEncodingBytes))
            let projected = try projection.project(schema: schema, nomenclature: nomenclature)
            let definition = knowledge.definition(schema: schema, projection: projection)
            audit.metric("dataDefinitionTermCount", definition?.termCount ?? 0)
            let definitionEvidence = try definition.map { try encoder.encode($0) }
            let evidence = try encoder.encodePathOrientation(projected)
            let initialContext = schema == .discovery || schema == .dataDefinition
                ? "" : "Static declarations (not runtime paths):\n" + evidence.text
            let dataDefinition = definition.flatMap { declared in
                definitionEvidence.map { knowledge.definitionContribution(declared, encoded: $0) }
            }
            let instructions = pathInstructions(
                tooling: pathStrategy,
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
                communication: strategy,
				streamsResponses: configuration.streamsResponses,
                maximumResponseTokens: policy.limits.maximumResponseTokens,
                maximumGuidedCorrectionAttempts: policy.limits.maximumGuidedCorrectionAttempts
            )
            let registrationAuditID = audit.recordRegistration(registration, instructions: instructions, initialContext: initialContext)
            audit.flush("Static disclosure and registration size")
            let registrationTokens = try await audit.measureRegistration(registration, model: model)
            audit.flush("Native registration")
            try await audit.measureInstructions(instructions, model: model)
            audit.flush("Instruction contributions")
            if let definitionEvidence {
                let count = try await audit.measure("dataDefinitionTokens") { try await model.tokenCount(for: definitionEvidence.text) }
                if count == nil { audit.metric("dataDefinitionUTF8Bytes", definitionEvidence.utf8Bytes) }
            } else { audit.metric("dataDefinitionTokens", 0) }
            let schemaTokens = try await audit.measure("initialContextTokens") {
                if initialContext.isEmpty { return 0 }
                return try await model.tokenCount(for: initialContext)
            }
            if schemaTokens == nil { audit.metric("initialContextUTF8Bytes", initialContext.utf8.count) }
            let overhead = registrationTokens.flatMap { a in schemaTokens.flatMap { b in a <= Int.max - b ? a + b : nil } }
            audit.metric("registrationAndInitialSchemaTokens", overhead)
            audit.flush("DataDefinition and initial context tokens")
            return .init(identity: .init(configuration: registration, capabilities: capabilities, catalogNamespace: source.namespace, initialContextIdentity: initialContext),
                         registrationAuditID: registrationAuditID, schema: schema, nomenclature: nomenclature, schemaBytes: definitionEvidence?.utf8Bytes ?? evidence.utf8Bytes,
                         dataDefinitionBytes: definitionEvidence?.utf8Bytes ?? 0, initialContext: initialContext,
                         overheadTokens: overhead, capacity: policy.capacity)
        }

        for schema in schemas {
            let candidate: SBJCommunicationPlan
            do { candidate = try await make(schema, essential) }
            catch SBJEncodingError.resourceLimit {
                audit.record(.disclosurePolicy, "Registration candidate \(schema) rejected by static encoding byte limit (\(policy.limits.maximumStaticEncodingBytes)).")
                if automatic { continue }
                throw SBJAIError.contextLimit
            }
            if !audit.recordBudget(policy: policy, overhead: candidate.overheadTokens, bytes: candidate.initialDisclosureBytes, automatic: automatic, schema: schema) { continue }
            var selected = candidate
            // Supplementary nomenclature is considered only after preserving
            // structural breadth and dialogue space. No arbitrary downgrade of
            // an explicitly requested nomenclature policy.
            if configuration.knowledgeIntegration.nomenclature == .automatic, schema != .discovery, schema != .dataDefinition,
               policy.capacity != nil, let basic = candidate.overheadTokens {
                do {
                    let detailed = try await make(schema, .complete)
                    let fits = audit.recordBudget(policy: policy, overhead: detailed.overheadTokens, bytes: detailed.initialDisclosureBytes, automatic: automatic, schema: schema)
                    if let total = detailed.overheadTokens, total - basic <= policy.limits.maximumSupplementaryNomenclatureTokens, fits {
                        selected = detailed
                    } else {
                        audit.record(.disclosurePolicy, "Supplementary nomenclature candidate not selected; retaining essential nomenclature.")
                    }
                } catch SBJEncodingError.resourceLimit {
                    audit.record(.disclosurePolicy, "Supplementary nomenclature candidate exceeds encoding byte limit; retaining essential nomenclature.")
                }
            }
            try Task.checkCancellation()
            cachedPlan = selected
            return selected
        }
        audit.record(.lifecycle, "Registration context limit: no permitted initial disclosure candidate fits the resource policy. No session or inference was attempted.")
        throw SBJAIError.contextLimit
    }

    var pathTooling: SBJAIToolingStrategy { configuration.toolingStrategy }

    private func pathInstructions(tooling: SBJAIToolingStrategy, capabilities: SBJAIInstructions.Capabilities,
                          knowledgeGuidance: String?, encodingGuidance: String?, dataDefinition: String?) -> SBJAIInstructions {
        SBJPathCommunicationInstructions(context: .init(capabilities: capabilities,
            communication: configuration.communication, tooling: tooling, domainInstructions: configuration.domainInstructions, enablesNaturalConversation: configuration.enablesNaturalConversation,
            verbosity: configuration.verbosity, knowledgeGuidance: knowledgeGuidance, encodingGuidance: encodingGuidance,
            dataDefinition: dataDefinition, includesExamples: configuration.includesInstructionExamples)).instructions
    }

    /// Canonical typed boundary for resolved-path providers. Native registration
    /// and per-turn resource/audit dispatch are separate from this execution API.
    func respond(toPath request: SBJPathRequest, runtimeSelection: Bool) async -> SBJPathResponse {
        if !runtimeSelection { return source.respond(toPath: request) }
        return await runtime.respond(toPath: request)
    }

    func resolvePathReview(_ id: UUID, decision: SBJAIReviewDecision) async -> SBJPathResponse {
        await runtime.resolvePathReview(id, decision: decision)
    }

    func encode(_ response: SBJPathResponse, maximumBytes: Int) throws -> SBJEncodedEvidence {
        let encoder = try SBJStructuralEncoder(encoding: configuration.encoding,
            context: .init(nomenclature: .essential, maximumUTF8Bytes: maximumBytes))
        return try encoder.encode(response)
    }

}

/// A bounded turn. Native callbacks and explicit provider tool-call loops share
/// this exact implementation, including capability and stale-operation checks.
@MainActor
final class SBJBridgeTurn<Root> {
    typealias Journal = @MainActor (SBJAIAudit.Event.Kind, String, UUID) -> Void
    private let bridge: SBJCommunicationBridge<Root>
    private let model: SBJModelLifecycle
    private let capabilities: SBJAIInstructions.Capabilities
    private let policy: SBJCommunicationResourcePolicy
    private let journal: Journal
    private let isCurrent: @MainActor () -> Bool
    private let reportProgress: @MainActor (SBJAssistantProgress) -> Void
    private let reportFailure: @MainActor (SBJSchemaFailure) -> Void
    private var remainingTokens: Int?
    private var remainingBytes: Int
    private var remainingArgumentBytes: Int
    private var calls = 0
    private var callIDs: Set<String> = []
    private var repeated: [String: (evidence: String, count: Int)] = [:]
    private var active = true
    private var executing = false

    init(bridge: SBJCommunicationBridge<Root>, model: SBJModelLifecycle,
         capabilities: SBJAIInstructions.Capabilities, policy: SBJCommunicationResourcePolicy,
         evidenceTokens: Int?, journal: @escaping Journal, isCurrent: @escaping @MainActor () -> Bool,
         reportProgress: @escaping @MainActor (SBJAssistantProgress) -> Void,
         reportFailure: @escaping @MainActor (SBJSchemaFailure) -> Void) {
        self.bridge = bridge; self.model = model; self.capabilities = capabilities; self.policy = policy
        remainingTokens = evidenceTokens; remainingBytes = policy.limits.maximumTurnEvidenceBytes
        remainingArgumentBytes = policy.limits.maximumTurnArgumentBytes
        self.journal = journal; self.isCurrent = isCurrent; self.reportProgress = reportProgress; self.reportFailure = reportFailure
    }

    func finish() { active = false }

    func checkActive() throws {
        try Task.checkCancellation()
        guard active, isCurrent() else { throw CancellationError() }
    }

    func execute(_ call: SBJAIToolCall) async throws -> String {
        try checkActive()
		// Native providers may issue parallel callbacks. Reentrant accounting
		// and effect ordering are not supported here; fail closed. Review a
		// serial dispatch policy separately with concurrent-call acceptance
		// tests before accepting overlapping operations.
        guard !executing else { throw SBJAIError.operationInProgress }
        executing = true
        defer { executing = false }
        guard calls < policy.limits.maximumToolCalls, callIDs.insert(call.id).inserted else { throw SBJAIError.communicationLimit }
        calls += 1
        guard call.arguments.count <= policy.limits.maximumArgumentBytes, call.arguments.count <= remainingArgumentBytes else {
            throw SBJAIError.communicationLimit
        }
        remainingArgumentBytes -= call.arguments.count
        let exchange = UUID()
        journal(.toolRequest, "Tool: \(call.name)\nCall ID: \(call.id)\nArguments:\n\(call.arguments.providerAuditPayload)", exchange)
        let argumentsTokens = try await model.optionalTokenCount(for: String(decoding: call.arguments, as: UTF8.self))
        try checkActive()
        journal(.resourceMeasurement, "wireArgumentTokens: \(argumentsTokens.map(String.init) ?? "unknown")", exchange)
        if let remainingTokens, let argumentsTokens, argumentsTokens > remainingTokens {
            journal(.lifecycle, "Structural argument context limit before execution: tokens=\(argumentsTokens), remaining=\(remainingTokens)", exchange)
            throw SBJAIError.contextLimit
        }
        return try await executePath(call, strategy: bridge.pathTooling, argumentsTokens: argumentsTokens, exchange: exchange)
    }

    private func executePath(_ call: SBJAIToolCall, strategy: SBJAIToolingStrategy,
                             argumentsTokens: Int?, exchange: UUID) async throws -> String {
        let response: SBJPathResponse
        do {
            guard let tool = SBJPathTool(rawValue: call.name),
                  SBJPathTool.available(strategy: strategy, capabilities: capabilities).contains(tool) else {
                throw SBJSchemaFailure.unauthorized
            }
            switch tool {
            case .resolve: reportProgress(.resolving)
            case .describe: reportProgress(.describing)
            case .read: reportProgress(.reading)
            case .write, .remove, .insert, .move, .transform, .ownership: reportProgress(.preparingChange)
            }
            let request = try tool.request(arguments: call.arguments)
            journal(.actorRequest, String(reflecting: request), exchange)
            response = await bridge.respond(toPath: request, runtimeSelection: capabilities.contains(.runtimeSelection))
            journal(.actorResponse, String(reflecting: response), exchange)
        } catch SBJSchemaFailure.unauthorized {
            journal(.toolRejection, "Tool not available in the active path strategy.", exchange)
            response = .failure(.init(path: nil, reason: .unauthorized))
        } catch SBJSchemaFailure.resourceLimit {
            journal(.toolRejection, "Path tool argument resource limit.", exchange)
            response = .failure(.init(path: nil, reason: .resourceLimit))
        } catch SBJSchemaFailure.invalidArgument(_, let expectedType, _) {
            journal(.toolRejection, "Invalid typed path operand.", exchange)
            response = .failure(.init(path: nil, reason: .invalidValue(expectedType: expectedType)))
        } catch {
            journal(.toolRejection, "Invalid path tool arguments: \(String(reflecting: error))", exchange)
            response = .failure(.init(path: nil, reason: .invalidPath))
        }
        try checkActive()
        reportProgress(.returningEvidence)
        let receipt: Bool
        switch response {
        case .transform, .write:
            receipt = true
            journal(.execution, String(reflecting: response), exchange)
        case .failure(let failure):
            receipt = false
            switch failure.reason {
            case .unauthorized: reportFailure(.unauthorized)
            case .resourceLimit: reportFailure(.resourceLimit)
            default: reportFailure(.unsupportedOperation)
            }
        default: receipt = false
        }
        var encoded: SBJEncodedEvidence
        do { encoded = try bridge.encode(response, maximumBytes: policy.limits.maximumEvidenceBytes) }
        catch SBJEncodingError.resourceLimit {
            if receipt { throw SBJAIError.executionEvidenceLimit }
            encoded = try bridge.encode(.failure(.init(path: nil, reason: .resourceLimit)), maximumBytes: policy.limits.maximumEvidenceBytes)
        }
        var tokens = try await model.optionalTokenCount(for: encoded.text)
        try checkActive()
        if encoded.utf8Bytes > remainingBytes || exceedsTokens(evidence: tokens, arguments: argumentsTokens) {
            if receipt { throw SBJAIError.executionEvidenceLimit }
            encoded = try bridge.encode(.failure(.init(path: nil, reason: .resourceLimit)), maximumBytes: policy.limits.maximumEvidenceBytes)
            tokens = try await model.optionalTokenCount(for: encoded.text)
            try checkActive()
        }
        guard encoded.utf8Bytes <= remainingBytes, !exceedsTokens(evidence: tokens, arguments: argumentsTokens) else {
            throw receipt ? SBJAIError.executionEvidenceLimit : SBJAIError.contextLimit
        }
        remainingBytes -= encoded.utf8Bytes
        if let tokens, let argumentsTokens, let remaining = remainingTokens {
            remainingTokens = max(0, remaining - tokens - argumentsTokens)
        } else { remainingTokens = nil }
        let key = call.name + ":" + call.arguments.base64EncodedString()
        let previous = repeated[key]
        let count = previous?.evidence == encoded.text ? (previous?.count ?? 0) + 1 : 1
        repeated[key] = (encoded.text, count)
        guard count <= policy.limits.maximumRepeatedExchanges else { throw SBJAIError.communicationLimit }
        journal(.encodedEvidence, encoded.text, exchange)
        journal(.resourceMeasurement, "Path evidence: \(encoded.utf8Bytes) bytes; tokens: \(tokens.map(String.init) ?? "unknown")", exchange)
        journal(.lifecycle, "Encoded path evidence ready to return to provider.", exchange)
        reportProgress(.waitingForModel)
        return encoded.text
    }

    private func exceedsTokens(evidence: Int?, arguments: Int?) -> Bool {
        guard let remaining = remainingTokens, let evidence, let arguments else { return false }
        return evidence > remaining || arguments > remaining - evidence
    }

}
