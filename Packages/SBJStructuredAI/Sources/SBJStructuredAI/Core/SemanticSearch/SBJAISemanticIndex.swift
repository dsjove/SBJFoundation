import Foundation
import SBJStructure

/// A searchable projection of the authoritative SBJStructure declaration catalog.
/// Static templates are reusable; concrete addresses are request-local projections.
public struct SBJAISemanticIndex: Sendable {
    /// Alternative nomenclature for one semantic address component.
    public struct Component: Sendable {
        public let primaryName: String
        public let aliases: [String]
        public let sourceName: String?
        public var names: [String] { [primaryName] + aliases + [sourceName].compactMap { $0 } }
    }

    public struct Entry: Sendable {
        public let path: [String]
        /// One-based positions requiring live member selection (including sets).
        public let memberPositions: [Int]
        public let primaryName: String
        public let aliases: [String]
        public let sourceName: String?
        public let ancestorComponents: [Component]
        public var ancestorNames: [String] { ancestorComponents.flatMap { [$0.primaryName] + $0.aliases } }
        public let descriptions: [String]
        public let kind: String
        /// Representative canonical declaration (nil for synthetic member metadata).
        public let declaration: SBJStructuralSemanticDeclaration?
        /// Semantic text for embeddings. No document values are included.
        public var searchText: String {
            var seen = Set<String>()
            return (ancestorComponents.flatMap(\.names) + [primaryName] + aliases + [sourceName].compactMap { $0 } + descriptions + (declaration?.vocabulary ?? []))
                .filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: "; ")
        }
    }

    public struct Candidate: Sendable, Codable, Equatable {
        public let path: [String]
        public let memberPositions: [Int]
        public let kind: String
        public let optionalDepth: Int?
        public let writable: Bool?
        public let score: Double
        public let lexical: Double
        public let embedding: Double?
        /// Realized address, when applicable. The template path remains the metadata identity.
        public let address: [String]?
        public var selectedPath: [String] { address ?? path }
        public var unresolvedMemberPositions: [Int] {
            memberPositions.filter { $0 > 0 && $0 <= selectedPath.count && selectedPath[$0 - 1] == "*" }
        }
        init(path: [String], memberPositions: [Int], kind: String, optionalDepth: Int?, writable: Bool?,
             score: Double, lexical: Double, embedding: Double?) {
            self.init(path: path, memberPositions: memberPositions, kind: kind, optionalDepth: optionalDepth,
                      writable: writable, score: score, lexical: lexical, embedding: embedding, address: nil)
        }
        init(path: [String], memberPositions: [Int], kind: String, optionalDepth: Int?, writable: Bool?,
             score: Double, lexical: Double, embedding: Double?, address: [String]?) {
            self.path = path; self.memberPositions = memberPositions; self.kind = kind
            self.optionalDepth = optionalDepth; self.writable = writable; self.score = score
            self.lexical = lexical; self.embedding = embedding; self.address = address
        }
    }

    public struct Result: Sendable, Codable {
        public let strategy: String
        public let candidates: [Candidate]
    }

    public let entries: [Entry]
    private let metadataByPath: [[String]: SBJSemanticValue]
    private let methodsByPath: [[String]: SBJStructuralSemanticMethod]

    public func method(for path: [String]) -> SBJStructuralSemanticMethod? { methodsByPath[path] }
    public var methodCount: Int { methodsByPath.count }

    private init(entries: [Entry], metadata: [[String]: SBJSemanticValue], methods: [[String]: SBJStructuralSemanticMethod]) {
        self.entries = entries
        self.metadataByPath = metadata
        self.methodsByPath = methods
    }

    /// Methods are a separate projection for consumers that understand invocation.
    /// Never add them to the property schema or the native read-tool index.
    func includingMethods(from catalog: SBJStructuralSemanticCatalog) -> Self {
        func normalized(_ path: [SBJStructuralSemanticStep]) -> [SBJStructuralSemanticStep] {
            path.filter { $0 != .optionalMember }
        }
        var candidates: [(Entry, SBJStructuralSemanticMethod)] = []
        for method in catalog.methods {
            let definition = method.definition
            let ownerPath = normalized(method.ownerPath)
            // Dictionary keys are not receivers in the document wire format.
            guard !ownerPath.contains(.dictionaryKey) else { continue }
            let owner: Entry?
            if ownerPath.isEmpty { owner = nil }
            else {
                let matches = entries.filter { entry in
                    entry.declaration.map { normalized($0.path) == ownerPath } == true
                }
                guard matches.count == 1 else { continue }
                owner = matches[0]
            }
            let signature = definition.identifier.parameters.map { "\($0.label ?? "_"):\($0.typeName)" }.joined(separator: ",")
            let component = "@method:\(definition.sourceName)(\(signature))->\(definition.identifier.returnTypeName)"
            let path = (owner?.path ?? []) + [component]
            let terms = definition.parameters.flatMap { parameter in
                [parameter.name, parameter.displayName] + parameter.aliases + [parameter.nomenclature?.summary, parameter.nomenclature?.details].compactMap { $0 }
            }
            let descriptions = [definition.nomenclature.summary, definition.nomenclature.details].compactMap { $0 } + terms
            candidates.append((Entry(path: path, memberPositions: owner?.memberPositions ?? [], primaryName: definition.displayName,
                aliases: definition.aliases, sourceName: definition.sourceName,
                ancestorComponents: (owner?.ancestorComponents ?? []) + (owner.map { [Component(primaryName: $0.primaryName, aliases: $0.aliases, sourceName: $0.sourceName)] } ?? []),
                descriptions: descriptions, kind: "method", declaration: nil), method))
        }
        let grouped = Dictionary(grouping: candidates, by: { $0.0.path })
        let propertyPaths = Set(entries.map(\.path))
        var metadata = metadataByPath
        var methods: [[String]: SBJStructuralSemanticMethod] = [:]
        var extended = entries
        for (entry, method) in candidates where grouped[entry.path]?.count == 1 && !propertyPaths.contains(entry.path) {
            extended.append(entry)
            methods[entry.path] = method
            metadata[entry.path] = SBJAIMethodSemantics.description(method)
        }
        return .init(entries: extended, metadata: metadata, methods: methods)
    }

    /// Full declared metadata for an exact declaration template; no live value or member is needed.
    public func description(for path: [String]) -> SBJSemanticValue? { metadataByPath[path] }

    init(structure: SBJStaticReadStructure) {
        typealias Step = SBJStaticReadStructure.Step
        let declarations = structure.declarations
        // The existing wire projection folds optional wrappers and dictionary
        // value markers. Use its exact titles, including case-specific payloads.
        let byPath = Dictionary(grouping: declarations, by: \.path)
        var metadata: [[String]: SBJSemanticValue] = [:]
        entries = declarations.compactMap { declaration in
            var prefix: [Step] = []
            var path: [String] = []
            var slots: [Int] = []
            var ancestors: [Component] = []
            var names: [String] = []
            var localAliases: [String] = []
            var source: String?
            var descriptions: [String] = []
            for step in declaration.path {
                prefix.append(step)
                switch step {
                case .member:
                    path.append("*")
                    slots.append(path.count)
                case .field(let name) where prefix.dropLast().last == .member &&
                    byPath[Array(prefix.dropLast(2))]?.first?.kind == .dictionary:
                    // Model paths address dictionary values directly. The key
                    // branch is intentionally not searchable as a value field.
                    guard name == "value" else { return nil }
                default:
                    guard let current = byPath[prefix]?.first else { return nil }
                    path.append(current.title)
                    if let name = names.first { ancestors.append(.init(primaryName: name, aliases: localAliases, sourceName: source)) }
                    names = [current.title]
                    localAliases = current.info?.aliases ?? []
                    if case .field(let name) = step { source = name } else { source = nil }
                    descriptions = [current.info?.summary, current.info?.details].compactMap { $0 }
                }
            }
            // Dictionary entry nodes do not have a distinct model declaration.
            // Collection member nodes retain the enclosing name rather than
            // indexing meaningless terms such as "Element" or "Value".
            let primary = names.first ?? declaration.title
            if path.isEmpty && declaration.kind == .structure { return nil }
            let kind: String
            switch declaration.kind {
            case .leaf: kind = "value"
            case .structure: kind = "structure"
            case .array: kind = "array"
            case .set: kind = "set"
            case .dictionary: kind = "dictionary"
            }
            if metadata[path] == nil { metadata[path] = declaration.metadata }
            return Entry(path: path, memberPositions: slots, primaryName: primary,
                         aliases: localAliases, sourceName: source, ancestorComponents: ancestors,
                         descriptions: descriptions, kind: kind, declaration: declaration.semanticDeclaration)
        }
        metadataByPath = metadata
        methodsByPath = [:]
    }

    /// A semantic address uses the same entry and matching strategy regardless
    /// of where its components were discovered. The template is retained only
    /// for metadata lookup and checked execution, not as a ranking weight.
    struct Address: Sendable {
        let template: Entry
        let entry: Entry
    }

    /// Score the static and realized addresses together, preserving each selected
    /// address and template identity. A score never establishes user intent.
    @concurrent
    func search(_ query: String, limit: Int, strategy: any SBJAISemanticMatchingStrategy,
                addresses: [Address]) async throws -> Result {
        try Task.checkCancellation()
        guard limit > 0, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .init(strategy: strategy.name, candidates: [])
        }
        let projected = entries.map { Address(template: $0, entry: $0) } + addresses
        let scores = try await strategy.scores(query: query, entries: projected.map(\.entry))
        try Task.checkCancellation()
        guard scores.count == projected.count else { throw SBJAISemanticSearchError.invalidScoreCount }
        let ranked = zip(projected, scores).enumerated().compactMap { offset, pair -> (Int, Candidate)? in
            let (address, score) = pair
            let template = address.template
            guard score.total.isFinite, score.lexical.isFinite, score.total > 0 else { return nil }
            func normalized(_ x: Double) -> Double { max(0, min(1, x)) }
            return (offset, .init(path: template.path, memberPositions: template.memberPositions, kind: template.kind,
                                 optionalDepth: template.declaration.flatMap { $0.optionalDepth > 0 ? $0.optionalDepth : nil },
                                 writable: template.declaration?.isWritable,
                                 score: normalized(score.total), lexical: normalized(score.lexical),
                                 embedding: score.embedding.flatMap { $0.isFinite ? normalized($0) : nil },
                                 address: address.entry.path == template.path ? nil : address.entry.path))
        }.sorted {
            if $0.1.score != $1.1.score { return $0.1.score > $1.1.score }
            if $0.1.path.count != $1.1.path.count { return $0.1.path.count < $1.1.path.count }
            return $0.0 < $1.0
        }
        struct Identity: Hashable { let template: [String]; let address: [String] }
        var seen = Set<Identity>()
        return .init(strategy: strategy.name, candidates: Array(ranked.map(\.1).filter {
            seen.insert(.init(template: $0.path, address: $0.selectedPath)).inserted
        }.prefix(limit)))
    }

    /// Scores are ranking weights, not probabilities. A strategy may return no
    /// embedding score; structural discovery remains available in that case.
    @concurrent
    public func search(_ query: String, limit: Int,
                       strategy: any SBJAISemanticMatchingStrategy) async throws -> Result {
        try await search(query, limit: limit, strategy: strategy, addresses: [])
    }
}

public enum SBJAISemanticSearchError: Error, Sendable {
    case invalidScoreCount
}


extension SBJAISemanticIndex {
    /// Immediate declared children in catalog order, independent of live members.
    /// An empty path denotes the root. Wildcards are literal template components.
    func children(of path: [String]) -> [Entry] {
        entries.filter { $0.path.count == path.count + 1 && $0.path.starts(with: path) }
    }
}

extension SBJAISemanticIndex.Entry {
    /// Declared type spelling for model orientation; not a persistent type identifier.
    var declaredTypeName: String? {
        declaration.map { String(describing: $0.unwrappedType) }
    }
}
