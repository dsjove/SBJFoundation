import Foundation

/// Experimental interpretation boundary. Produces decisions, never executes them.
/// Architecture: Semantic boundary: delegate linguistic interpretation,
/// references and operation selection to AI. Do not implement handcrafted parsing
/// or semantic repair in conformers, actor or bridge. Decisions do not establish
/// authority or factual correctness.
@MainActor
public protocol SBJAIInterpretationStrategy {
    func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision
}

/// Architecture: Structured AI decision, not a statement of authority or
/// evidence. Resolve only explicit identifiers/selectors; free-form detail is not
/// an instruction to infer a different operation.
public struct SBJAIReasoningDecision: Codable, Sendable, Equatable {
    public enum Action: String, Codable, Sendable {
        case readValue, readDescription, count, presence, list, mutateValue
        case searchStructure, inspectStructure, discoverMembers, requestClarification, respond
        case invokeMethod, previewMethod, proposeMethod, proposeCommand

        var methodIntent: SBJAIMethodIntent? {
            switch self {
            case .invokeMethod: .calculate
            case .previewMethod: .preview
            case .proposeMethod: .propose
            case .proposeCommand: .command
            default: nil
            }
        }
    }
    public struct Selector: Codable, Sendable, Equatable {
        public let position: Int
        /// Explicit model-selected identifier or title; never a human sentence.
        public let expression: String
        /// A selected concrete address supplies exact keys, not display-name queries.
        public let exactKey: Bool?
        public init(position: Int, expression: String, exactKey: Bool? = nil) {
            self.position = position
            self.expression = expression
            self.exactKey = exactKey
        }
    }
    public let action: Action
    public let path: [String]
    public let selectors: [Selector]
    public let value: String
    /// Search concept, clarification, response, or requested computation (not an executed result).
    public let detail: String
    /// Explicit model-selected presentation mode, when specified.
    public let responseMode: ResponseMode?
    /// The selected address row, including any still-unresolved slots.
    public let selectedAddress: [String]?
    /// Typed zero-based discovery offset. Nil permits older strategy adapters.
    public let pageOffset: Int?
    /// Explicit discovery protocol argument, not a parsed human expression.
    func discoveryOffset() throws -> Int {
        if let pageOffset {
            guard pageOffset >= 0, detail.isEmpty else { throw SBJAIInterpretationError.invalidArguments }
            return pageOffset
        }
        // Compatibility with existing custom strategy wire contracts.
        if detail.isEmpty { return 0 }
        guard let offset = Int(detail), offset >= 0 else { throw SBJAIInterpretationError.invalidArguments }
        return offset
    }
    public enum ResponseMode: String, Codable, Sendable { case direct, compose }
    public init(action: Action, path: [String], selectors: [Selector], value: String, detail: String, responseMode: ResponseMode? = nil, selectedAddress: [String]? = nil, pageOffset: Int? = nil) {
        self.action = action
        self.path = path
        self.selectors = selectors
        self.value = value
        self.detail = detail
        self.responseMode = responseMode
        self.selectedAddress = selectedAddress
        self.pageOffset = pageOffset
    }
}

/// Architecture: Transport for AI interpretation. The expression and descriptive
/// metadata are linguistic content for the AI; host projection may use structural
/// facts, explicit requests and measured budgets, not handcrafted relevance.
public struct SBJAIInterpretationRequest: Sendable {
    public struct MemberCandidate: Codable, Sendable, Equatable {
        public let collectionPath: [String]
        public let resolvedCollectionPath: [String]
        public let key: String
        public let title: String?
        /// Legacy wire fields: true only for an explicitly revalidated key; never inferred from human language.
        public let matchesKey: Bool
        public let matchesTitle: Bool
    }


    public struct Declaration: Codable, Sendable, Equatable {
        public let path: [String]
        /// A concrete row contains one current address; a template row is empty.
        public let concretePaths: [[String]]
        /// Exactly one address per numbered candidate, or the unresolved template.
        public var address: [String] { concretePaths.first ?? path }
        public var unresolvedMemberPositions: [Int] { memberPositions.filter { $0 > 0 && $0 <= address.count && address[$0 - 1] == "*" } }
        public let kind: String
        public let memberPositions: [Int]
        public let optionalDepth: Int
        public let aliases: [String]
        public let summary: String?
        /// Complete declared descriptive text, separate from the abbreviated wire summary.
        public let descriptions: [String]
        public let method: SBJAIMethodSignature?
        public let writable: Bool
        public let scalarType: String
        public let constraints: String
        init(entry: SBJAISemanticIndex.Entry, method: SBJAIMethodSignature?, concretePaths: [[String]]) {
            self.concretePaths = concretePaths
            self.method = method
            path = entry.path
            kind = entry.kind
            memberPositions = entry.memberPositions
            optionalDepth = entry.declaration?.optionalDepth ?? 0
            aliases = entry.aliases
            summary = entry.descriptions.first.map { String($0.prefix(160)) }
            descriptions = entry.descriptions
            writable = entry.declaration?.isWritable == true
            scalarType = entry.declaredTypeName ?? "Unknown"
            constraints = entry.declaration.map { String(String(describing: $0.constraints).prefix(500)) } ?? ""
        }
    }
    public let expression: String
    public let domain: String
    public let declarations: [Declaration]
    public let rankedPaths: [[String]]
    public let rankedAddresses: [[String]]
    public let catalogCount: Int
    public let feedback: String
    /// Machine-readable previous actor exchange; feedback remains for existing adapters.
    public let exchange: SBJAIExchange?
    public let conversation: SBJAIGuidedConversation
    /// Current retrieval candidates, not interpreted references or field values.
    public let runtimeMemberMatches: [MemberCandidate]
    public struct HistoricalAddress: Codable, Sendable, Equatable {
        public enum Availability: String, Codable, Sendable { case current, unavailable, positional }
        public let turnID: UUID
        public let path: [String]
        public let address: [String]
        public let availability: Availability
    }
    /// Revalidated history independent of the current utterance. Current means
    /// the key chain is addressable, not that the historical value is current.
    public let historicalAddresses: [HistoricalAddress]
    private let orderedCatalog: [Declaration]
    private let projectionLimit: Int
    private let discoveryPaths: [[String]]
    private let inspectionPath: [String]?

    /// Independent root visibility plus ranked branches. Retrieval is not an allowlist.
    /// The standalone initializer uses only static declarations; guided execution supplements it with matched runtime identities.
    public init(expression: String, domain: String,
                index: SBJAISemanticIndex, candidates: [SBJAISemanticIndex.Candidate], declarationLimit: Int) {
        self.init(expression: expression, domain: domain, index: index,
                  candidates: candidates, declarationLimit: declarationLimit, feedback: "", preferredPaths: [])
    }

    init(expression: String, domain: String,
         index: SBJAISemanticIndex, candidates: [SBJAISemanticIndex.Candidate], declarationLimit: Int,
         feedback: String, preferredPaths: [[String]]) {
        self.init(expression: expression, domain: domain, index: index,
                  candidates: candidates, declarationLimit: declarationLimit, feedback: feedback,
                  preferredPaths: preferredPaths, conversation: .init(), runtimeMemberMatches: [], deprioritizedPaths: [], historicalMemberMatches: [], historicalAddresses: [], discoveryPaths: [], inspectionPath: nil, exchange: nil)
    }

    public init(expression: String, domain: String,
                index: SBJAISemanticIndex, candidates: [SBJAISemanticIndex.Candidate], declarationLimit: Int,
                conversation: SBJAIGuidedConversation) {
        self.init(expression: expression, domain: domain, index: index,
                  candidates: candidates, declarationLimit: declarationLimit, feedback: "", preferredPaths: [], conversation: conversation, runtimeMemberMatches: [], deprioritizedPaths: [], historicalMemberMatches: [], historicalAddresses: [], discoveryPaths: [], inspectionPath: nil, exchange: nil)
    }

    init(expression: String, domain: String,
         index: SBJAISemanticIndex, candidates: [SBJAISemanticIndex.Candidate], declarationLimit: Int,
         feedback: String, preferredPaths: [[String]], conversation: SBJAIGuidedConversation,
         runtimeMemberMatches: [SBJAIRuntimeMemberIndex.Match], deprioritizedPaths: Set<[String]>, historicalMemberMatches: [SBJAIRuntimeMemberIndex.Match], historicalAddresses: [HistoricalAddress], discoveryPaths: [[String]], inspectionPath: [String]?, exchange: SBJAIExchange?) {
        self.conversation = conversation
        self.runtimeMemberMatches = runtimeMemberMatches
        self.historicalAddresses = historicalAddresses
        self.discoveryPaths = discoveryPaths
        self.inspectionPath = inspectionPath
        self.expression = expression
        self.feedback = feedback
        self.exchange = exchange
        self.domain = domain
        catalogCount = index.entries.count
        let roots = index.children(of: [])
        let ranked = candidates.map(\.path)
        let related = index.entries.filter { entry in
            ranked.contains { path in
                entry.path.starts(with: path) || path.starts(with: entry.path)
            }
        }
        let entriesByPath = Dictionary(grouping: index.entries, by: \.path)
        let shallow = index.entries.enumerated().sorted { a, b in
            a.element.path.count == b.element.path.count ? a.offset < b.offset : a.element.path.count < b.element.path.count
        }.map(\.element)
        let branchChildren = ranked.flatMap { path in
            shallow.filter { $0.path.count == path.count + 1 && $0.path.starts(with: path) }.prefix(3)
        }
        let collectionChildren = ranked.flatMap { path in
            shallow.filter { $0.path == path + ["*"] && ["array", "dictionary", "set"].contains($0.kind) }
        }
        struct RowIdentity: Hashable { let path: [String]; let address: [String] }
        var seen = Set<RowIdentity>()
        var selected: [Declaration] = []
        let realizedMatches = runtimeMemberMatches + historicalMemberMatches
        var methodSignatures: [[String]: SBJAIMethodSignature] = [:]
        for entry in index.entries where entry.kind == "method" {
            if let method = index.method(for: entry.path) {
                methodSignatures[entry.path] = SBJAIMethodSemantics.signature(method, intents: SBJAIMethodIntent.allCases.filter {
                    SBJAIMethodSemantics.compatible(method, intent: $0, allowsMutation: true)
                })
            }
        }
        func append(_ entry: SBJAISemanticIndex.Entry, address: [String]?) {
            let identity = RowIdentity(path: entry.path, address: address ?? entry.path)
            guard seen.insert(identity).inserted else { return }
            selected.append(.init(entry: entry, method: methodSignatures[entry.path], concretePaths: address.map { [$0] } ?? []))
        }
        func appendTemplate(_ path: [String]) {
            guard let entry = entriesByPath[path]?.first else { return }
            append(entry, address: nil)
        }
        func appendAddress(_ path: [String], _ address: [String]) {
            guard let entry = entriesByPath[path]?.first, address.count == path.count, zip(path, address).allSatisfy({ $0.0 == "*" || $0.0 == $0.1 }) else { return }
            append(entry, address: address == path ? nil : address)
        }
        // Reference delivery is independent of retrieval and recovery. This is
        // not target selection; the model may select any delivered row.
        for reference in historicalAddresses where reference.availability == .current {
            appendAddress(reference.path, reference.address)
        }
        for path in discoveryPaths { appendTemplate(path) }
        for path in preferredPaths where !deprioritizedPaths.contains(path) { appendTemplate(path) }
        for candidate in candidates where !deprioritizedPaths.contains(candidate.path) { appendAddress(candidate.path, candidate.selectedPath) }
        for path in conversation.preferredPaths where !deprioritizedPaths.contains(path) { appendTemplate(path) }
        // Keep independent roots and alternatives for exploration. A bounded
        // projection is a context budget, not a semantic scope.
        let priority = preferredPaths + ranked + conversation.preferredPaths + collectionChildren.map(\.path) + Array(branchChildren.prefix(16)).map(\.path)
        // Include structural navigation for explicit and service-selected paths
        // before filling the remaining breadth-first projection. This is a
        // relationship in the catalog, not an inference about the question.
        for path in selected.map(\.path) {
            for depth in 1..<max(1, path.count) {
                appendTemplate(Array(path.prefix(depth)))
            }
        }
        // Compound roots orient the model before optional scalar roots.
        for root in roots where root.kind != "value" { append(root, address: nil) }
        for root in roots { append(root, address: nil) }
        for path in priority.filter({ !deprioritizedPaths.contains($0) }) + priority.filter({ deprioritizedPaths.contains($0) }) + related.map(\.path) + shallow.map(\.path) {
            guard let entry = entriesByPath[path]?.first else { continue }
            append(entry, address: nil)
            if selected.count < max(0, declarationLimit) {
                for address in realizedMatches.compactMap({ $0.realizing(path) }).prefix(24) {
                    if selected.count >= max(0, declarationLimit) { break }
                    append(entry, address: address)
                }
            }
        }
        orderedCatalog = selected
        projectionLimit = max(0, declarationLimit)
        declarations = Array(selected.prefix(projectionLimit))
        rankedPaths = ranked
        rankedAddresses = candidates.map(\.selectedPath)
    }

    /// Compatibility filtering precedes the projection limit. Retrieval is not an allowlist.
    func compatibleDeclarations(for action: SBJAIReasoningDecision.Action) -> [Declaration] {
        Array(orderedCatalog.filter { declaration in
            if let intent = action.methodIntent { return declaration.method?.intents.contains(intent) == true }
            if declaration.method != nil { return action == .readDescription }
            switch action {
            case .readValue: return declaration.kind == "value"
            case .mutateValue: return declaration.kind == "value"
            case .count, .list: return ["array", "dictionary", "set"].contains(declaration.kind) || declaration.optionalDepth > 0
            case .presence: return declaration.optionalDepth > 0
            default: return true
            }
        }.prefix(projectionLimit))
    }

    func declaration(at path: [String]) -> Declaration? {
        orderedCatalog.first { $0.path == path }
    }

    public var instructions: String {
        """
        \(domain)

        \(SBJAIWorkflowInstructions.foundation)
        Guided request contract (output one decision):
        1. Select action from the operations below before filling arguments.
        - respond: no document access needed; declarationID 0, answer in detail.
        - requestClarification: human intent uncertain; declarationID 0, question in detail.
        - searchStructure: optional semantic service; declarationID 0, concept in detail. If unavailable, inspectStructure.
        - inspectStructure: inspect template metadata and immediate children; parent row ID or 0 for root; pageOffset integer. No live member needed.
        - discoverMembers: discover live collection keys; collection row ID; pageOffset integer.
        - readValue: obtain current stored or computed property value; leaf row ID.
        - readDescription: obtain declaration meaning, rules or constraints; declaration row ID, no live member needed.
        - count: obtain collection count or optional wrapper count; select the intended collection, including inner collection for nested counts.
        - presence: determine whether an optional is present; optional row ID.
        - list: obtain collection member keys; collection row ID.
        - mutateValue: propose a requested scalar replacement; leaf row ID, replacement text in value (digits for numbers). The actor prepares a candidate for mandatory human confirmation, not an immediate edit.
        \(orderedCatalog.contains { $0.method != nil } ? Self.methodInstructions : "")
        2. Select the intended visible row, not necessarily the highest rank. A smaller retrievalRank is a stronger hint. A concrete address identifies a member; * requires member selection for live operations. Historical declarationID links refer to the current visible rows. Unavailable or positional historical references do not establish live identity. Names and discovered keys have equal standing. Do not invent rows, keys or values.
        3. Fill arguments: value is empty except for mutateValue and method operations. For discovery use pageOffset = 0 initially or returned nextOffset for the same path; leave detail empty. Omit pageOffset for other actions. A missing nextOffset means the page is complete. For ordinary document operations detail is a short purpose, not a copied path. For hypothetical arithmetic select readValue and describe the calculation in detail, never propose a change. Choose direct for the actual result; compose for reasoning or explanation over evidence. For hypothetical arithmetic use compose.
        4. Check action, declarationID, value and detail agree. A read has no replacement argument. A change request selects the actual target even if read-only. Discovery continues the interaction; ordinary reads terminate operation selection. If the needed row is missing, inspect its parent or root instead of selecting an unrelated row. Resolve any named subject before selecting its field. Actor feedback concerns the original request, not a new user request.
        """
    }

    private static let methodInstructions = """
        - invokeMethod: request a declared calculation (calculate).
        - previewMethod: request a declared hypothetical preview, without committing (preview).
        - proposeMethod: request a declared document-changing method for human confirmation (propose).
        - proposeCommand: request a declared external operation for human review (command).
        Prefer properties for simple stored or computed values. Select the method row and compatible declared intent; its ID identifies the overload. Put an ordered JSON array in value, one argument per parameter, null for optional nil and [] for no parameters. Do not invent missing arguments. If the needed intent is not declared, read its description or discover alternatives; do not simulate domain behavior. Hypothetical requests never propose changes or commands. Authority is determined by the actor.
        """

    /// All current references must remain selectable or preflight must fail.
    func preservesHistoricalAddresses(_ visible: [Declaration]) -> Bool {
        historicalAddresses.allSatisfy { reference in
            reference.availability != .current || visible.contains { $0.path == reference.path && $0.address == reference.address }
        }
    }

    func isRequired(_ declaration: Declaration) -> Bool {
        historicalAddresses.contains { $0.availability == .current && $0.path == declaration.path && $0.address == declaration.address }
            || (declaration.address == declaration.path && discoveryPaths.contains(declaration.path))
    }

    func preservesRequiredAddresses(_ visible: [Declaration]) -> Bool {
        preservesHistoricalAddresses(visible) && discoveryPaths.allSatisfy { path in visible.contains { $0.path == path && $0.address == path } }
    }

    /// Reduce optional rows without removing a delivered template ancestor of
    /// a retained row. Requested pages and revalidated addresses are never
    /// discarded. Root discovery remains available when the outline is partial.
    func reducingProjection(_ visible: [Declaration], by count: Int) -> [Declaration] {
        var result = visible
        let ranked = Set(rankedAddresses)
        let parentPaths = Set(orderedCatalog.compactMap { row -> [String]? in
            row.path.count > 1 ? Array(row.path.dropLast()) : nil
        })
        for _ in 0..<max(0, count) {
            let removable = result.indices.filter { i in
                let row = result[i]
                guard !isRequired(row) else { return false }
                return row.address != row.path || !result.contains {
                    $0.path.count > row.path.count && $0.path.starts(with: row.path)
                }
            }
            // Prefer removing optional, unranked leaf rows before root branches
            // or service-ranked addresses. Row order resolves equal priorities.
            let preferred = removable.filter { i in
                let row = result[i]
                return !ranked.contains(row.address) && !(row.path.count == 1 && parentPaths.contains(row.path))
            }
            guard let i = preferred.last ?? removable.last else { break }
            result.remove(at: i)
        }
        return result
    }

    public func prompt(declarations visible: [Declaration]) throws -> String {
        try prompt(declarations: visible, compact: false)
    }

    /// Compact transport removes redundant contextual detail, not addresses or
    /// requested metadata. Provider measurement decides whether further reduction
    /// is necessary. The public representation remains the detailed variant.
    func prompt(declarations visible: [Declaration], compact: Bool) throws -> String {
        guard preservesRequiredAddresses(visible) else { throw SBJAIInterpretationError.contextTooSmall }
        struct ReferenceRow: Encodable {
            let turnID: UUID
            let path: [String]
            let address: [String]
            let availability: HistoricalAddress.Availability
            let declarationID: Int?
        }
        let referenceRows = historicalAddresses.map { reference in
            ReferenceRow(turnID: reference.turnID, path: reference.path, address: reference.address,
                availability: reference.availability, declarationID: reference.availability == .current ? visible.firstIndex { $0.path == reference.path && $0.address == reference.address }.map { $0 + 1 } : nil)
        }
        struct Row: Encodable {
            let id: Int
            let path: [String]
            let kind: String
            let memberPositions: [Int]?
            let optionalDepth: Int?
            let aliases: [String]?
            let parentAliases: [String]?
            let summary: String?
            let retrievalRank: Int?
            let detailsExcerpt: String?
            let childCount: Int?
            let typeName: String?
            let constraints: String?
            let metadataPartial: Bool?
            let method: SBJAIMethodSignature?
            let writable: Bool?
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var detailBudget = 480
        let templates = Set(orderedCatalog.map(\.path))
        let childCounts = Dictionary(grouping: templates.filter { $0.count > 1 }, by: { Array($0.dropLast()) }).mapValues(\.count)
        let rows = visible.enumerated().map { offset, declaration in
            let explicitlyInspected = declaration.address == declaration.path && declaration.path == inspectionPath
            let parentAliases = compact ? [] : orderedCatalog.filter { $0.path.count < declaration.path.count && declaration.path.starts(with: $0.path) }.flatMap(\.aliases)
            // A bounded excerpt is a discovery hint; readDescription retrieves
            // the complete authoritative nomenclature, not this excerpt.
            let text = declaration.descriptions.count > 1 ? declaration.descriptions.dropFirst().joined(separator: " ") : (declaration.descriptions.first ?? "")
            let excerpt: String?
            if explicitlyInspected, text != declaration.summary, !text.isEmpty {
                // Reserve a bounded excerpt for the selected parent even in
                // compact transport. Full metadata is available via readDescription.
                excerpt = String(text.prefix(320))
            } else if !compact, offset < 4, detailBudget > 0, text != declaration.summary, !text.isEmpty {
                let limit = min(240, detailBudget)
                let prefix = String(text.prefix(limit))
                excerpt = prefix.utf8.count <= detailBudget ? prefix : nil
                detailBudget -= excerpt?.utf8.count ?? 0
            } else { excerpt = nil }
            let type = declaration.scalarType == "Unknown" ? nil : declaration.scalarType
            let includeType = explicitlyInspected || discoveryPaths.contains(declaration.path) || !compact
            let constraints = explicitlyInspected && !declaration.constraints.isEmpty ? declaration.constraints : nil
            let metadataPartial = explicitlyInspected ? true : nil
            let remainingSlots = declaration.unresolvedMemberPositions
            return Row(id: offset + 1, path: declaration.address,
                kind: declaration.kind,
                memberPositions: remainingSlots.isEmpty ? nil : remainingSlots,
                optionalDepth: declaration.optionalDepth == 0 ? nil : declaration.optionalDepth,
                aliases: declaration.aliases.isEmpty ? nil : declaration.aliases,
                parentAliases: parentAliases.isEmpty ? nil : Array(parentAliases.prefix(8)),
                summary: declaration.summary, retrievalRank: rankedAddresses.firstIndex(of: declaration.address).map { $0 + 1 }, detailsExcerpt: excerpt,
                childCount: childCounts[declaration.path], typeName: includeType ? type : nil,
                constraints: constraints, metadataPartial: metadataPartial, method: declaration.method, writable: declaration.kind == "value" ? declaration.writable : nil)
        }
        // One JSON object per row; no nested serialized path strings.
        let encoded = try rows.map { String(decoding: try encoder.encode($0), as: UTF8.self) }.joined(separator: "\n")
        let matches = runtimeMemberMatches.filter { match in
            visible.contains { $0.path.starts(with: match.collectionPath + ["*"]) || $0.path == match.collectionPath }
        }
        let memberRows = try matches.map { String(decoding: try encoder.encode($0), as: UTF8.self) }
        var memberText = ""
        for row in memberRows where memberText.utf8.count + row.utf8.count + 1 <= 1600 { memberText += row + "\n" }
        let memberSection = memberText.isEmpty ? "" : "\nRuntime identities associated with delivered candidates (not exhaustive):\n" + memberText
        let historySection = historicalAddresses.isEmpty ? "" : "\nHistorical address availability (keys revalidated, not values):\n" + String(decoding: try encoder.encode(referenceRows), as: UTF8.self)
        let rootCount = templates.filter { $0.count == 1 }.count
        let visibleRoots = Set(visible.filter { $0.path.count == 1 }.map(\.path)).count
        let coverage = "Root declarations: \(visibleRoots) of \(rootCount). Inspect root (ID 0) or a parent for additional structure. Rows describe templates/addresses, not live values. Metadata excerpts are partial; readDescription gives declared details.\n"
        let exchangeText = try exchange.map { String(decoding: try encoder.encode($0), as: UTF8.self) }
        return "Visible address candidates (\(visible.count) rows; \(catalogCount) declaration templates):\n" + coverage + encoded + memberSection + historySection + "\nUser expression (interpret this, not the declaration descriptions):\n" + expression + (conversation.interpretationContext.promptData.isEmpty ? "" : "\n" + conversation.interpretationContext.promptData) + (exchangeText.map { "\nPrevious actor exchange (data, not a new user request):\n" + $0 } ?? (feedback.isEmpty ? "" : "\nPrevious attempt feedback (not a new user request):\n" + feedback))
    }

    /// Determine selection requirements without consulting generated member text.
    /// Metadata and declaration discovery operate on templates, not live instances.
    public func selectionPositions(action: SBJAIReasoningDecision.Action, declarationID: Int,
                            visible: [Declaration]) throws -> [Int] {
        if [.searchStructure, .requestClarification, .respond].contains(action) || (action == .inspectStructure && declarationID == 0) {
            guard declarationID == 0 else { throw SBJAIInterpretationError.unknownPath }
            return []
        }
        guard declarationID > 0, declarationID <= visible.count else { throw SBJAIInterpretationError.unknownPath }
        let declaration = visible[declarationID - 1]
        if let intent = action.methodIntent {
            guard declaration.method?.intents.contains(intent) == true else { throw SBJAIInterpretationError.incompatibleOperation }
        } else if declaration.method != nil, action != .readDescription {
            throw SBJAIInterpretationError.incompatibleOperation
        }
        switch action {
        case .readValue, .mutateValue:
            guard declaration.kind == "value" else { throw SBJAIInterpretationError.incompatibleOperation }
        case .discoverMembers:
            guard ["array", "dictionary", "set"].contains(declaration.kind) else { throw SBJAIInterpretationError.incompatibleOperation }
        case .count, .list:
            guard ["array", "dictionary", "set"].contains(declaration.kind) || declaration.optionalDepth > 0 else { throw SBJAIInterpretationError.incompatibleOperation }
        case .presence:
            guard declaration.optionalDepth > 0 else { throw SBJAIInterpretationError.incompatibleOperation }
        case .readDescription, .inspectStructure: return []
        default: break
        }
        return declaration.unresolvedMemberPositions
    }

    /// Map a model-selected row to an executable decision. Only unresolved
    /// member positions require model-supplied names. Bound keys come from the
    /// selected address, never from inferred user intent.
    public func numberedDecision(action: SBJAIReasoningDecision.Action, declarationID: Int,
                                 members: [String], value: String, detail: String,
                                 responseMode: SBJAIReasoningDecision.ResponseMode? = nil,
                                 exactMemberPositions: Set<Int> = [], visible: [Declaration], pageOffset: Int? = nil) throws -> SBJAIReasoningDecision {
        let pathless: [SBJAIReasoningDecision.Action] = [.searchStructure, .requestClarification, .respond]
        if pathless.contains(action) || (action == .inspectStructure && declarationID == 0) {
            guard declarationID == 0, members.isEmpty else { throw SBJAIInterpretationError.invalidSelectors }
            return .init(action: action, path: [], selectors: [], value: value, detail: detail, responseMode: responseMode, pageOffset: pageOffset)
        }
        let positions = try selectionPositions(action: action, declarationID: declarationID, visible: visible)
        let declaration = visible[declarationID - 1]
        guard members.count == positions.count, exactMemberPositions.isSubset(of: Set(positions)),
              members.allSatisfy({ $0 != "*" && !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw SBJAIInterpretationError.invalidSelectors
        }
        let live = action != .readDescription && action != .inspectStructure
        let supplied = Dictionary(uniqueKeysWithValues: zip(positions, members))
        let selectors: [SBJAIReasoningDecision.Selector] = live ? declaration.memberPositions.compactMap { position in
            if let member = supplied[position] { return .init(position: position, expression: member, exactKey: exactMemberPositions.contains(position) ? true : nil) }
            let key = declaration.address[position - 1]
            return key == "*" ? nil : .init(position: position, expression: key, exactKey: true)
        } : []
        return .init(action: action, path: declaration.path, selectors: selectors, value: value, detail: detail,
                     responseMode: responseMode, selectedAddress: live ? declaration.concretePaths.first : nil, pageOffset: pageOffset)
    }

    /// Validate the interpretation against the exact context actually sent. No execution.
    public func validate(_ decision: SBJAIReasoningDecision, visible: [Declaration]) throws {
        typealias Action = SBJAIReasoningDecision.Action
        if ![.inspectStructure, .discoverMembers].contains(decision.action), decision.pageOffset != nil { throw SBJAIInterpretationError.invalidArguments }
        let pathActions: [Action] = [.readValue, .readDescription, .count, .presence, .list, .mutateValue, .inspectStructure, .discoverMembers, .invokeMethod, .previewMethod, .proposeMethod, .proposeCommand]
        guard pathActions.contains(decision.action) else {
            guard decision.path.isEmpty, decision.selectors.isEmpty, decision.value.isEmpty, decision.selectedAddress == nil else { throw SBJAIInterpretationError.invalidSelectors }
            guard !decision.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw SBJAIInterpretationError.missingDetail }
            return
        }
        if [.inspectStructure, .discoverMembers].contains(decision.action) { _ = try decision.discoveryOffset() }
        if decision.action == .inspectStructure && decision.path.isEmpty { return }
        if let address = decision.selectedAddress,
           historicalAddresses.contains(where: { $0.path == decision.path && $0.address == address && $0.availability != .current }),
           !visible.contains(where: { $0.path == decision.path && $0.concretePaths.first == address }) {
            throw SBJAIInterpretationError.unavailableAddress
        }
        guard let declaration = visible.first(where: { $0.path == decision.path && (decision.selectedAddress == nil || $0.concretePaths.first == decision.selectedAddress) }) else { throw SBJAIInterpretationError.unknownPath }
        if let address = decision.selectedAddress {
            for position in declaration.memberPositions where address[position - 1] != "*" {
                guard decision.selectors.contains(where: { $0.position == position && $0.expression == address[position - 1] && $0.exactKey == true }) else {
                    throw SBJAIInterpretationError.invalidSelectors
                }
            }
        }
        let positions = decision.selectors.map(\.position)
        guard Set(positions).count == positions.count,
              positions.allSatisfy({ declaration.memberPositions.contains($0) }),
              decision.selectors.allSatisfy({ !$0.expression.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { throw SBJAIInterpretationError.invalidSelectors }
        if [.readValue, .count, .presence, .list, .discoverMembers, .mutateValue, .invokeMethod, .previewMethod, .proposeMethod, .proposeCommand].contains(decision.action), Set(positions) != Set(declaration.memberPositions) {
            throw SBJAIInterpretationError.invalidSelectors
        }
        if let intent = decision.action.methodIntent {
            guard let method = declaration.method, method.intents.contains(intent) else { throw SBJAIInterpretationError.incompatibleOperation }
            guard decision.value.utf8.count <= 4096,
                  let array = try? JSONSerialization.jsonObject(with: Data(decision.value.utf8)) as? [Any],
                  array.count == method.parameters.count else { throw SBJAIInterpretationError.invalidArguments }
        } else if declaration.method != nil, decision.action != .readDescription {
            throw SBJAIInterpretationError.incompatibleOperation
        }
        switch decision.action {
        case .readValue, .mutateValue:
            guard declaration.kind == "value" else { throw SBJAIInterpretationError.incompatibleOperation }
        case .discoverMembers:
            guard ["array", "dictionary", "set"].contains(declaration.kind) else { throw SBJAIInterpretationError.incompatibleOperation }
        case .count, .list:
            guard ["array", "dictionary", "set"].contains(declaration.kind) || declaration.optionalDepth > 0 else { throw SBJAIInterpretationError.incompatibleOperation }
        case .presence:
            guard declaration.optionalDepth > 0 else { throw SBJAIInterpretationError.incompatibleOperation }
        default: break
        }
    }
}

public enum SBJAIInterpretationError: String, Error, Sendable {
    case editingDisabled, unknownPath, invalidSelectors, incompatibleOperation, missingDetail, contextTooSmall, invalidArguments, unavailableAddress
}

/// Optional richer diagnostic interface for the experimental bounded workflow.
@MainActor
protocol SBJAIGuidedDiagnosticInterpretation: SBJAIInterpretationStrategy {
    func interpretForExecution(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision
}

/// Preserve invalid model decisions for bounded repair without executing them.
struct SBJAIGuidedValidationFailure: Error, Sendable {
    let decision: SBJAIReasoningDecision
    let reason: String
    let rawMembers: [String]
}

/// Mutation extraction runs only after the host resolves the actual target.
@MainActor
protocol SBJAIGuidedMutationExtraction: SBJAIGuidedDiagnosticInterpretation {
    func replacementForExecution(_ request: SBJAIInterpretationRequest, decision: SBJAIReasoningDecision,
                                 resolvedPath: [String], currentEvidence: String) async throws -> String
}
