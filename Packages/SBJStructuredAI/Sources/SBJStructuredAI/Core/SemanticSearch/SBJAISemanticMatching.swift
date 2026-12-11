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

    /// Bounded edit-distance similarity for literal identifier phrases; ranking only.
    static func phraseSimilarity(_ query: [String], _ name: String) -> Double {
        let target = words(name)
        guard !target.isEmpty, target.count <= query.count else { return 0 }
        func similarity(_ a: String, _ b: String) -> Double {
            if a == b { return 1 }
            let x = Array(a), y = Array(b)
            guard min(x.count, y.count) >= 4, max(x.count, y.count) <= 64,
                  abs(x.count - y.count) <= 2 else { return 0 }
            var previous = Array(0...y.count)
            for (i, c) in x.enumerated() {
                var row = [i + 1]
                for (j, d) in y.enumerated() {
                    row.append(min(row[j] + 1, previous[j + 1] + 1, previous[j] + (c == d ? 0 : 1)))
                }
                previous = row
            }
            let distance = previous[y.count]
            return distance <= 2 ? 1 - Double(distance) / Double(max(x.count, y.count)) : 0
        }
        var best = 0.0
        for offset in 0...(query.count - target.count) {
            let scores = zip(query[offset..<(offset + target.count)], target).map(similarity)
            if scores.allSatisfy({ $0 >= 0.75 }) { best = max(best, scores.reduce(0, +) / Double(scores.count)) }
        }
        return best
    }

    static func containsLiteralOrdinal(_ text: String, key: String) -> Bool {
        let escaped = NSRegularExpression.escapedPattern(for: key)
        return text.range(of: escaped + #"(?![0-9])"#, options: .regularExpression) != nil
    }

    private static let stopWords: Set<String> = ["a", "an", "the", "of", "for", "to", "is", "are", "was", "what", "which", "how", "many", "much", "does", "do", "did", "can", "could", "please", "show", "tell", "me", "s", "and", "in", "on", "with", "has", "have"]

    static func terms(_ text: String) -> Set<String> { Set(words(text)).subtracting(stopWords) }

    // Strip conversational possessives from the query, not from declaration names.
    // A request for "my name" should match Name; qualifiers such as max,
    // current, optional and member names must remain available to ranking.
    static func queryTerms(_ text: String) -> Set<String> {
        terms(text).subtracting(["my", "your", "our"])
    }

    static func exactLocalMatch(_ requested: Set<String>, entry: SBJAISemanticIndex.Entry) -> Bool {
        !requested.isEmpty && ([entry.primaryName] + entry.aliases).contains { terms($0) == requested }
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
        let weighted = Double(localHits.count) + 0.8 * Double(sourceHits.count) + 0.35 * Double(ancestorHits.count) + 0.12 * Double(descriptionHits.count)
        guard weighted > 0 else { return 0 }
        let localCoverage = Double(localHits.count + sourceHits.count) / Double(max(1, min(requested.count, primary.count)))
        var score = min(0.99, 0.72 * weighted / denominator + 0.28 * min(1, localCoverage))
        // A full local name/alias occurring in a longer request (e.g. a
        // named receiver) outranks incidental words in descriptive prose.
        if ([primary] + alternatives).contains(where: { !$0.isEmpty && $0.isSubset(of: requested) }) {
            score = max(score, 0.80 + 0.08 * min(1, Double(localHits.count) / denominator) + 0.08 * Double(ancestorHits.count) / denominator)
        } else if localHits.isEmpty && sourceHits.isEmpty {
            score = min(score, 0.30)
        }
        // A qualified request that is fully explained by the local declaration
        // (including its source identifier) and ancestry should outrank a parent
        // matching only the qualifier. Descriptions alone cannot earn this boost.
        if !ancestorHits.isEmpty, !localHits.union(sourceHits).isEmpty,
           localHits.union(sourceHits).union(ancestorHits) == requested {
            score = max(score, 0.93)
        }
        // Matching an unqualified name within a qualified name is useful but not an
        // exact match. Do not let a qualified name outrank an exact alias.
        if ([primary] + alternatives).contains(where: { requested.isStrictSubset(of: $0) }) {
            score = min(score, 0.90)
        }
        // An unresolved wildcard is not a discovered key. Prefer a fully
        // addressed field for otherwise similar unqualified matches. Realized
        // member addresses have no such penalty.
        if !entry.memberPositions.isEmpty && requested.intersection(inherited.subtracting(local)).isEmpty {
            score *= 0.97
        }
        return score
    }

    @concurrent
    public func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
        try Task.checkCancellation()
        let requested = Self.queryTerms(query)
        let literalWords = Array(Self.words(query).prefix(256))
        return try entries.map { entry in
            try Task.checkCancellation()
            let exact = Self.score(requested, entry: entry)
            let local = ([entry.primaryName] + entry.aliases).map { Self.phraseSimilarity(literalWords, $0) }.max() ?? 0
            let ancestry = entry.ancestorNames.map { Self.phraseSimilarity(literalWords, $0) }.max() ?? 0
            let score = max(exact, (0.76 * local + 0.17 * ancestry) * (entry.memberPositions.isEmpty ? 1 : 0.97))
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
