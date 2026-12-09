import Foundation
import SBJStructure

/// A searchable projection of the authoritative SBJStructure declaration catalog.
/// Paths are model-facing templates, never live collection addresses.
public struct SBJAISemanticIndex: Sendable {
    public struct Entry: Sendable {
        public let path: [String]
        /// One-based positions requiring live member selection (including sets).
        public let memberPositions: [Int]
        public let primaryName: String
        public let aliases: [String]
        public let sourceName: String?
        public let ancestorNames: [String]
        public let descriptions: [String]
        public let kind: String
        /// Representative canonical declaration (nil for synthetic member metadata).
        public let declaration: SBJStructuralSemanticDeclaration?
        /// English text for embeddings. No document values are included.
        public var searchText: String {
            var seen = Set<String>()
            return (ancestorNames + [primaryName] + aliases + descriptions + (declaration?.vocabulary ?? []))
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
    }

    public struct Result: Sendable, Codable {
        public let strategy: String
        public let candidates: [Candidate]
    }

    public let entries: [Entry]
    private let metadataByPath: [[String]: SBJSemanticValue]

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
            var ancestors: [String] = []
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
                    ancestors += names + localAliases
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
                         aliases: localAliases, sourceName: source, ancestorNames: ancestors,
                         descriptions: descriptions, kind: kind, declaration: declaration.semanticDeclaration)
        }
        metadataByPath = metadata
    }

    /// Scores are ranking weights, not probabilities. A strategy may return no
    /// embedding score; lexical retrieval remains available in that case.
    @concurrent
    public func search(_ query: String, limit: Int,
                       strategy: any SBJAISemanticMatchingStrategy) async throws -> Result {
        try Task.checkCancellation()
        guard limit > 0, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .init(strategy: strategy.name, candidates: [])
        }
        let scores = try await strategy.scores(query: query, entries: entries)
        try Task.checkCancellation()
        guard scores.count == entries.count else { throw SBJAISemanticSearchError.invalidScoreCount }
        let ranked = zip(entries, scores).enumerated().compactMap { index, pair -> (Int, Candidate)? in
            let (entry, score) = pair
            guard score.total.isFinite, score.lexical.isFinite, score.total > 0 else { return nil }
            func normalized(_ x: Double) -> Double { (max(0, min(1, x)) * 1000).rounded() / 1000 }
            return (index, .init(path: entry.path, memberPositions: entry.memberPositions, kind: entry.kind,
                                 optionalDepth: entry.declaration.flatMap { $0.optionalDepth > 0 ? $0.optionalDepth : nil },
                                 writable: entry.declaration?.isWritable,
                                 score: normalized(score.total), lexical: normalized(score.lexical),
                                 embedding: score.embedding.flatMap { $0.isFinite ? normalized($0) : nil }))
        }.sorted {
            if $0.1.score != $1.1.score { return $0.1.score > $1.1.score }
            if $0.1.path.count != $1.1.path.count { return $0.1.path.count < $1.1.path.count }
            return $0.0 < $1.0
        }
        return .init(strategy: strategy.name, candidates: Array(ranked.prefix(limit).map(\.1)))
    }
}

public enum SBJAISemanticSearchError: Error, Sendable {
    case invalidScoreCount
}
