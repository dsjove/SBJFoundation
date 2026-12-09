import Foundation

public struct SBJAISemanticScore: Sendable {
    public let total: Double
    public let lexical: Double
    public let embedding: Double?
    public init(total: Double, lexical: Double, embedding: Double?) {
        self.total = total; self.lexical = lexical; self.embedding = embedding
    }
}

/// A retrieval strategy is independent of the inference provider. Results must
/// correspond one-for-one to entries, in input order. Zero means no match.
public protocol SBJAISemanticMatchingStrategy: Sendable {
    var name: String { get }
    func prepare() async throws
    func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore]
}

public extension SBJAISemanticMatchingStrategy {
    func prepare() async throws {}
}

public struct SBJAILexicalSemanticMatching: SBJAISemanticMatchingStrategy {
    public init() {}
    public var name: String { "lexical" }

    static func words(_ text: String) -> [String] {
        let split = text.replacingOccurrences(of: "([a-z0-9])([A-Z])", with: "$1 $2", options: .regularExpression)
        return split.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }

    private static let stopWords: Set<String> = ["a", "an", "the", "of", "for", "to", "is", "are", "was", "what", "which", "how", "many", "much", "does", "do", "did", "can", "could", "please", "show", "tell", "me", "s", "and", "in", "on", "with", "has", "have"]

    static func terms(_ text: String) -> Set<String> { Set(words(text)).subtracting(stopWords) }

    // Strip conversational possessives from the query, not from declaration names.
    // A request for "my name" should match Name; qualifiers such as max,
    // current, optional and member names must remain available to ranking.
    static func queryTerms(_ text: String) -> Set<String> {
        terms(text).subtracting(["my", "your", "our"])
    }

    static func score(_ requested: Set<String>, entry: SBJAISemanticIndex.Entry) -> Double {
        guard !requested.isEmpty else { return 0 }
        let primary = terms(entry.primaryName)
        let alternatives = entry.aliases.map(terms)
        if requested == primary || alternatives.contains(requested) {
            return entry.memberPositions.isEmpty ? 1 : 0.94
        }
        let local = alternatives.reduce(primary) { $0.union($1) }
        let source = terms(entry.sourceName ?? "")
        let inherited = terms(entry.ancestorNames.joined(separator: " "))
        let descriptions = terms(entry.descriptions.joined(separator: " "))
        let denominator = Double(requested.count)
        let localHits = requested.intersection(local)
        let sourceHits = requested.intersection(source).subtracting(localHits)
        let ancestorHits = requested.intersection(inherited).subtracting(localHits).subtracting(sourceHits)
        let descriptionHits = requested.intersection(descriptions).subtracting(localHits).subtracting(sourceHits).subtracting(ancestorHits)
        let weighted = Double(localHits.count) + 0.8 * Double(sourceHits.count) + 0.5 * Double(ancestorHits.count) + 0.35 * Double(descriptionHits.count)
        guard weighted > 0 else { return 0 }
        let localCoverage = Double(localHits.count + sourceHits.count) / Double(max(1, min(requested.count, primary.count)))
        var score = min(0.99, 0.72 * weighted / denominator + 0.28 * min(1, localCoverage))
        // Matching HP within Max HP, for example, is useful but not an
        // exact match. Do not let a qualified name outrank an exact alias.
        if ([primary] + alternatives).contains(where: { requested.isStrictSubset(of: $0) }) {
            score = min(score, 0.90)
        }
        // A collection member needs additional live resolution. Prefer a
        // direct document field for otherwise similar unqualified matches,
        // but preserve ancestry evidence for explicitly qualified requests.
        if !entry.memberPositions.isEmpty && requested.intersection(inherited.subtracting(local)).isEmpty {
            score *= 0.97
        }
        return score
    }

    @concurrent
    public func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
        try Task.checkCancellation()
        let requested = Self.queryTerms(query)
        return try entries.map { entry in
            try Task.checkCancellation()
            let score = Self.score(requested, entry: entry)
            return .init(total: score, lexical: score, embedding: nil)
        }
    }
}

/// Embedding implementations must return comparable similarities in [0, 1],
/// or nil when no vector is available. They may cache declaration vectors.
public protocol SBJAIEmbeddingProvider: Sendable {
    func prepare() async throws
    func similarities(query: String, documents: [String]) async throws -> [Double?]
}

public extension SBJAIEmbeddingProvider {
    func prepare() async throws {}
}

public struct SBJAIHybridSemanticMatching: SBJAISemanticMatchingStrategy {
    public let embedding: any SBJAIEmbeddingProvider
    public let name: String
    public init(embedding: any SBJAIEmbeddingProvider, name: String) {
        self.embedding = embedding; self.name = name
    }

    public static var standard: any SBJAISemanticMatchingStrategy {
        #if canImport(NaturalLanguage) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        SBJAIHybridSemanticMatching(embedding: SBJAIAppleSentenceEmbedding.shared, name: "apple-sentence+lexical")
        #else
        SBJAILexicalSemanticMatching()
        #endif
    }

    public func prepare() async throws {
        do { try await embedding.prepare() }
        catch is CancellationError { throw CancellationError() }
        catch { try Task.checkCancellation() } // lexical retrieval remains usable
    }

    @concurrent
    public func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
        let lexical = try await SBJAILexicalSemanticMatching().scores(query: query, entries: entries)
        let similarities: [Double?]
        do { similarities = try await embedding.similarities(query: query, documents: entries.map(\.searchText)) }
        catch is CancellationError { throw CancellationError() }
        catch { try Task.checkCancellation(); return lexical }
        try Task.checkCancellation()
        guard similarities.count == lexical.count else { return lexical }
        return zip(lexical, similarities).map { baseline, similarity in
            guard let similarity, similarity.isFinite, (0...1).contains(similarity) else { return baseline }
            // Preserve exact names/aliases and strong lexical matches. A low
            // similarity alone must not manufacture a candidate.
            let boost = similarity >= 0.50 ? (1 - baseline.lexical) * 0.65 * similarity : 0
            return .init(total: baseline.lexical + boost, lexical: baseline.lexical, embedding: similarity)
        }
    }
}
