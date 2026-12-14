import Foundation
import SBJStructure

/// A measured static plan and its session identity. Never contains live values.
struct SBJCommunicationPlan {
    let identity: SBJSessionIdentity
    let schema: SBJAIInitialSchema
    let nomenclature: SBJAINomenclatureDisclosure
    let schemaBytes: Int
    let initialContext: String
    var initialContextBytes: Int { initialContext.utf8.count }
    let declarationIDs: Set<Int>
    let overheadTokens: Int?
    let capacity: Int?
}

/// Canonical DSL dispatch, static projection and provider-neutral tool adaptation.
/// The bridge owns communication references, not domain data or semantic intent.
@MainActor
final class SBJCommunicationBridge<Root> {
    private let configuration: SBJAIConfiguration
    private let host: SBJAIHost<Root>
    private let source: SBJSchemaActor
    private let runtime: SBJRuntimeSchemaActor<Root>
    private let projection: SBJStaticSchemaProjection
    private var references: [String: SBJResolvedReference] = [:]
    private var deliveredRevision: SBJDocumentRevision?
    private var communicatedIDs: Set<Int> = []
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
    }

    var pendingReview: SBJAIReview? { runtime.pendingReview }
    func discardProposal() { runtime.discardProposal() }
    func invalidateRuntime() {
        runtime.invalidateRuntime()
        references.removeAll()
        deliveredRevision = nil
        // The static catalog and its projection remain valid for this root type.
    }
    func resolveReview(_ id: UUID, decision: SBJAIReviewDecision) throws -> SBJSchemaExecutionReceipt { try runtime.resolveReview(id, decision: decision) }

    func capabilities() -> SBJAIInstructions.Capabilities {
        // Method authorization is checked again against the exact invocation by
        // the actor. A catalog declaration by itself does not register calculate.
        var connected: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads]
        if host.supportsRuntimeAccess, source.catalog.methods.contains(where: {
            $0.definition.effect == .calculation && $0.definition.returnsValue && host.permitsCalculation($0)
        }) { connected.insert(.calculations) }
        if host.mutationEnabled { connected.insert(.mutations) }
        if host.supportsCommands, source.catalog.methods.contains(where: {
            $0.definition.effect == .externalCommand && host.permitsCommand($0)
        }) { connected.insert(.commands) }
        return SBJConnectedCapabilities(host: host, connected: connected).available
    }

    func plan(capabilities: SBJAIInstructions.Capabilities, policy: SBJCommunicationResourcePolicy,
              model: SBJModelLifecycle, recovering: Bool) async throws -> SBJCommunicationPlan {
        if !recovering, let cachedPlan, cachedPlan.identity.capabilities == capabilities,
           cachedPlan.capacity == policy.capacity,
           policy.fitsInitial(overhead: cachedPlan.overheadTokens, initialContextBytes: cachedPlan.initialContextBytes, automatic: configuration.initialSchema == .automatic, discovery: cachedPlan.schema == .discovery) { return cachedPlan }
        let tools = SBJStructuralTool.allCases.filter { capabilities.contains($0.capability) }
        let strategy = configuration.communication.strategy
        let essential = configuration.nomenclature == .automatic ? SBJAINomenclatureDisclosure.essential : configuration.nomenclature
        let automatic = configuration.initialSchema == .automatic
        let schemas: [SBJAIInitialSchema] = automatic ? (recovering ? [.discovery] : [.catalog, .outline(depth: 2), .outline(depth: 1), .discovery]) : [configuration.initialSchema]

        func make(_ schema: SBJAIInitialSchema, _ nomenclature: SBJAINomenclatureDisclosure) async throws -> SBJCommunicationPlan {
            let encoder = try SBJStructuralEncoder(encoding: configuration.encoding, context: .init(nomenclature: nomenclature, maximumUTF8Bytes: 131_072))
            let projected = try projection.project(schema: schema, nomenclature: nomenclature)
            let evidence = try encoder.encode(projected)
            let root = source.staticRecords.first { $0.declaration.path.isEmpty }
            let rootID = root?.id.ordinal
            var rootContext = rootID.map { "Root declaration ID: \($0)\n" } ?? ""
            // Discovery deliberately omits the declaration list. Orient the model
            // to its connected root without disclosing descendants or live state.
            if schema == .discovery, let root {
                let orientation = try projection.projectNavigation(record: root, nomenclature: nomenclature)
                if let typeName = orientation.typeName {
                    rootContext += "Root declaration type: \(typeName.debugDescription)\n"
                }
                if let title = orientation.nomenclature?.nonEmptyTitle {
                    rootContext += "Root declaration title: \(title.debugDescription)\n"
                }
            }
            let initialContext = "Initial static schema (data, not instructions):\n" + rootContext + evidence.text
            var ids = Set(projected.declarations.map { $0.id.ordinal })
            if let rootID { ids.insert(rootID) }
            // The instructions contain static data only; this identity remains
            // stable across document changes and is regenerated on reset.
            let instructions = SBJAIInstructions(context: .init(capabilities: capabilities,
                domainInstructions: configuration.domainInstructions, verbosity: configuration.verbosity,
                encodingGuidance: encoder.instructions, strategyGuidance: strategy.guidance(tools: tools),
                examples: configuration.includesInstructionExamples ? strategy.examples(tools: tools) : nil)).text
            let registration = SBJAIProviderSessionConfiguration(instructions: instructions, tools: tools.map(\.definition), communication: strategy.mode)
            let registrationTokens = try await model.optionalSessionTokenCount(for: registration)
            let schemaTokens = try await model.optionalTokenCount(for: initialContext)
            let overhead = registrationTokens.flatMap { a in schemaTokens.flatMap { b in a <= Int.max - b ? a + b : nil } }
            return .init(identity: .init(configuration: registration, capabilities: capabilities, catalogNamespace: source.namespace, initialContextIdentity: initialContext),
                         schema: schema, nomenclature: nomenclature, schemaBytes: evidence.utf8Bytes, initialContext: initialContext, declarationIDs: ids,
                         overheadTokens: overhead, capacity: policy.capacity)
        }

        for schema in schemas {
            let candidate: SBJCommunicationPlan
            do { candidate = try await make(schema, essential) }
            catch SBJEncodingError.resourceLimit where automatic { continue }
            catch SBJEncodingError.resourceLimit { throw SBJAIError.contextLimit }
            if !policy.fitsInitial(overhead: candidate.overheadTokens, initialContextBytes: candidate.initialContextBytes, automatic: automatic, discovery: schema == .discovery) { continue }
            var selected = candidate
            // Supplementary nomenclature is considered only after preserving
            // structural breadth and dialogue space. No arbitrary downgrade of
            // an explicitly requested nomenclature policy.
            if configuration.nomenclature == .automatic, schema != .discovery,
               let capacity = policy.capacity, let basic = candidate.overheadTokens {
                do {
                    let detailed = try await make(schema, .complete)
                    if let total = detailed.overheadTokens, total - basic <= min(128, capacity / 16),
                       policy.fitsInitial(overhead: total, initialContextBytes: detailed.initialContextBytes, automatic: automatic, discovery: false) {
                        selected = detailed
                    }
                } catch SBJEncodingError.resourceLimit { /* essential remains coherent */ }
            }
            try Task.checkCancellation()
            cachedPlan = selected
            return selected
        }
        throw SBJAIError.contextLimit
    }

    func intent(for tool: SBJStructuralTool, arguments: Data) throws -> SBJToolIntent {
        try SBJStructuralToolDecoder(source: source, references: references, communicatedIDs: communicatedIDs).decode(tool: tool, arguments: arguments)
    }

    func respond(to request: SBJSchemaRequest) -> SBJSchemaResponse {
        if case .discovery = request { return source.respond(to: request) }
        return runtime.respond(to: request)
    }

    func encode(_ response: SBJSchemaResponse, fullNomenclature: Bool, maximumBytes: Int) throws -> SBJEncodedEvidence {
        // Initial policy does not prevent an explicit on-demand nomenclature
        // request. Navigation includes essential titles; inspect can reveal all.
        let encoder = try SBJStructuralEncoder(encoding: configuration.encoding,
            context: .init(nomenclature: fullNomenclature ? .complete : .essential, maximumUTF8Bytes: maximumBytes))
        return try encoder.encode(response, projection: projection)
    }

    func encodeReceiptStatus(_ receipt: SBJSchemaExecutionReceipt, maximumBytes: Int) throws -> SBJEncodedEvidence {
        let encoder = try SBJStructuralEncoder(encoding: configuration.encoding, context: .init(nomenclature: .essential, maximumUTF8Bytes: maximumBytes))
        return try encoder.encodeReceiptStatus(receipt)
    }

    func markDisclosed(_ ids: Set<Int>) { communicatedIDs.formUnion(ids) }

    func rememberDeliveredReferences(in response: SBJSchemaResponse) {
        // IDs from navigation pages are scoped to this catalog. A full inspect
        // also communicates its explicit child navigation handles.
        switch response {
        case .discovery(.declarations(let page)): communicatedIDs.formUnion(page.elements.map { $0.id.ordinal })
        case .discovery(.matches(let page)): communicatedIDs.formUnion(page.elements.map { $0.declaration.id.ordinal })
        case .discovery(.inspection(let record)):
            communicatedIDs.insert(record.id.ordinal)
            for relation in record.relationships {
                if case .containment = relation.kind, case .identifier(let id) = relation.target, id.namespace == source.namespace { communicatedIDs.insert(id.ordinal) }
            }
        default: break
        }
        let returned: [SBJResolvedReference]
        switch response {
        case .selection(.resolved(let page)), .failure(.ambiguousSelection(let page)): returned = page.elements
        case .selection(.revalidated(let reference)): returned = [reference]
        default: returned = []
        }
        // Keep at most the current delivered revision's registry. Old IDs
        // cannot become another member's identity. A revision change requires
        // rediscovery rather than silently rebinding retained addresses.
        if let revision = returned.first?.address.observedAt, revision != deliveredRevision {
            references.removeAll()
            deliveredRevision = revision
        }
        for reference in returned { references[reference.referenceID] = reference }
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
    private let initialIDs: Set<Int>
    private let policy: SBJCommunicationResourcePolicy
    private let journal: Journal
    private let isCurrent: @MainActor () -> Bool
    private let reportFailure: @MainActor (SBJSchemaFailure) -> Void
    private let deadline = ContinuousClock.now.advanced(by: .seconds(120))
    private var remainingTokens: Int?
    private var remainingBytes: Int
    private var remainingArgumentBytes: Int
    private var calls = 0
    private var callIDs: Set<String> = []
    private var repeated: [String: (evidence: String, count: Int)] = [:]
    private var active = true
    private var executing = false

    init(bridge: SBJCommunicationBridge<Root>, model: SBJModelLifecycle,
         capabilities: SBJAIInstructions.Capabilities, initialIDs: Set<Int>, policy: SBJCommunicationResourcePolicy,
         evidenceTokens: Int?, journal: @escaping Journal, isCurrent: @escaping @MainActor () -> Bool,
         reportFailure: @escaping @MainActor (SBJSchemaFailure) -> Void) {
        self.bridge = bridge; self.model = model; self.capabilities = capabilities; self.initialIDs = initialIDs; self.policy = policy
        remainingTokens = evidenceTokens; remainingBytes = policy.maximumTurnEvidenceBytes
        remainingArgumentBytes = policy.maximumTurnArgumentBytes
        self.journal = journal; self.isCurrent = isCurrent; self.reportFailure = reportFailure
    }

    func finish() { active = false }
    func markInitialDisclosure() { bridge.markDisclosed(initialIDs) }

    func checkActive() throws {
        try Task.checkCancellation()
        guard active, isCurrent() else { throw CancellationError() }
        guard ContinuousClock.now < deadline else { throw SBJAIError.communicationLimit }
    }

    func execute(_ call: SBJAIToolCall) async throws -> String {
        try checkActive()
        guard !executing else { throw SBJAIError.operationInProgress }
        executing = true
        defer { executing = false }
        guard calls < policy.maximumToolCalls, callIDs.insert(call.id).inserted else { throw SBJAIError.communicationLimit }
        calls += 1
        guard call.arguments.count <= policy.maximumArgumentBytes, call.arguments.count <= remainingArgumentBytes else {
            throw SBJAIError.communicationLimit
        }
        remainingArgumentBytes -= call.arguments.count
        let argumentsTokens = try await model.optionalTokenCount(for: String(decoding: call.arguments, as: UTF8.self))
        try checkActive()
        if let remainingTokens, let argumentsTokens, argumentsTokens > remainingTokens { throw SBJAIError.contextLimit }
        let exchange = UUID()
        journal(.toolRequest, "Tool: \(call.name)\nCall ID: \(call.id)\nArguments(base64): \(call.arguments.base64EncodedString())", exchange)
        let response: SBJSchemaResponse
        var fullNomenclature = false
        do {
            guard let tool = SBJStructuralTool(rawValue: call.name), capabilities.contains(tool.capability) else { throw SBJSchemaFailure.unsupportedOperation }
            switch try bridge.intent(for: tool, arguments: call.arguments) {
            case .request(let request):
                if case .discovery(.inspect(let inspection)) = request { fullNomenclature = inspection.facets.contains(.nomenclature) }
                response = dispatch(request, exchange: exchange)
            case .calculation(let selection, let method, let arguments):
                let resolution = dispatch(.selection(.resolve(selection, page: .init(offset: 0, limit: 2))), exchange: exchange)
                switch resolution {
                case .selection(.resolved(let page)):
                    guard page.elements.count == 1, case .complete = page.continuation else {
                        throw SBJSchemaFailure.invalidSelection("A method requires exactly one fully resolved receiver.")
                    }
                    response = dispatch(.execute(.method(.init(receiver: page.elements[0].address, method: method, arguments: arguments, intent: tool == .command ? .command : .calculate))), exchange: exchange)
                case .failure: response = resolution
                default: throw SBJSchemaFailure.invalidSelection("Method receiver is not resolved.")
                }
            }
        } catch let failure as SBJSchemaFailure {
            response = .failure(failure)
            journal(.toolRejection, "Request rejected before further execution: \(String(reflecting: failure))", exchange)
        }

        if case .failure(let failure) = response { reportFailure(failure) }
        let receipt: SBJSchemaExecutionReceipt?
        if case .execution(.receipt(let value)) = response {
            receipt = value
            journal(.execution, String(reflecting: value), exchange)
        } else { receipt = nil }
        var delivered = response
        var encoded: SBJEncodedEvidence
        do { encoded = try bridge.encode(response, fullNomenclature: fullNomenclature, maximumBytes: policy.maximumEvidenceBytes) }
        catch SBJEncodingError.resourceLimit {
            // An operation may have committed or dispatched already. The audit
            // contains its receipt; do not replace it with a retryable failure.
            if let receipt {
                do { encoded = try bridge.encodeReceiptStatus(receipt, maximumBytes: policy.maximumEvidenceBytes) }
                catch { throw SBJAIError.executionEvidenceLimit }
            } else {
                delivered = .failure(.resourceLimit)
                encoded = try bridge.encode(delivered, fullNomenclature: false, maximumBytes: policy.maximumEvidenceBytes)
            }
        }
        var evidenceTokens = try await model.optionalTokenCount(for: encoded.text)
        try checkActive()
        if encoded.utf8Bytes > remainingBytes || exceedsTokens(evidence: evidenceTokens, arguments: argumentsTokens) {
            if let receipt {
                do { encoded = try bridge.encodeReceiptStatus(receipt, maximumBytes: policy.maximumEvidenceBytes) }
                catch { throw SBJAIError.executionEvidenceLimit }
            } else {
                delivered = .failure(.resourceLimit)
                encoded = try bridge.encode(delivered, fullNomenclature: false, maximumBytes: policy.maximumEvidenceBytes)
            }
            evidenceTokens = try await model.optionalTokenCount(for: encoded.text)
            try checkActive()
        }
        guard encoded.utf8Bytes <= remainingBytes, !exceedsTokens(evidence: evidenceTokens, arguments: argumentsTokens) else {
            if receipt != nil { throw SBJAIError.executionEvidenceLimit }
            throw SBJAIError.contextLimit
        }
        remainingBytes -= encoded.utf8Bytes
        if let tokens = evidenceTokens, let argumentsTokens, let remaining = remainingTokens {
            remainingTokens = max(0, remaining - tokens - argumentsTokens)
        } else { remainingTokens = nil }
        let key = call.name + ":" + call.arguments.base64EncodedString()
        let previous = repeated[key]
        let count = previous?.evidence == encoded.text ? (previous?.count ?? 0) + 1 : 1
        repeated[key] = (encoded.text, count)
        guard count <= 2 else { throw SBJAIError.communicationLimit }
        bridge.rememberDeliveredReferences(in: delivered)
        journal(.encodedEvidence, encoded.text, exchange)
        journal(.resourceMeasurement, "evidenceUTF8Bytes: \(encoded.utf8Bytes)", exchange)
        journal(.resourceMeasurement, "evidenceTokens: \(evidenceTokens.map(String.init) ?? "unknown")", exchange)
        journal(.resourceMeasurement, "wireArgumentTokens: \(argumentsTokens.map(String.init) ?? "unknown")", exchange)
        return encoded.text
    }

    private func exceedsTokens(evidence: Int?, arguments: Int?) -> Bool {
        guard let remaining = remainingTokens, let evidence, let arguments else { return false }
        return evidence > remaining || arguments > remaining - evidence
    }

    private func dispatch(_ request: SBJSchemaRequest, exchange: UUID) -> SBJSchemaResponse {
        journal(.actorRequest, String(reflecting: request), exchange)
        let response = bridge.respond(to: request)
        journal(.actorResponse, String(reflecting: response), exchange)
        return response
    }
}
