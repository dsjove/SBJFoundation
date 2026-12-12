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

    // Normalize possessive syntax only in expressions, never in declared keys.
    static func queryWords(_ text: String) -> [String] {
        words(text.replacingOccurrences(of: #"(?i)[’']s\b"#, with: "", options: .regularExpression))
    }

    /// Bounded typo matching: at most one edit per four characters, at most two
    /// edits overall. Short identifiers must match literally. These are edit
    /// budgets, not score floors or overrides.
    static func wordSimilarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1 }
        let x = Array(a), y = Array(b)
        let length = max(x.count, y.count)
        let budget = min(2, min(x.count, y.count) / 4)
        guard budget > 0, length <= 64, abs(x.count - y.count) <= budget else { return 0 }
        var previous = Array(0...y.count)
        for (i, c) in x.enumerated() {
            var row = [i + 1]
            for (j, d) in y.enumerated() {
                row.append(min(row[j] + 1, previous[j + 1] + 1, previous[j] + (c == d ? 0 : 1)))
            }
            previous = row
        }
        let distance = previous[y.count]
        return distance <= budget ? 1 - Double(distance) / Double(length) : 0
    }

    /// Literal identifier phrases for bounded runtime candidate discovery.
    static func phraseSimilarity(_ query: [String], _ name: String) -> Double {
        let target = words(name)
        guard !target.isEmpty, target.count <= query.count else { return 0 }
        var best = 0.0
        for offset in 0...(query.count - target.count) {
            let scores = zip(query[offset..<(offset + target.count)], target).map { wordSimilarity($0, $1) }
            if scores.allSatisfy({ $0 > 0 }) { best = max(best, scores.reduce(0, +) / Double(scores.count)) }
        }
        return best
    }

    static func containsLiteralOrdinal(_ text: String, key: String) -> Bool {
        let escaped = NSRegularExpression.escapedPattern(for: key)
        return text.range(of: escaped + #"(?![0-9])"#, options: .regularExpression) != nil
    }

    private static let stopWords: Set<String> = ["a", "an", "the", "of", "for", "to", "is", "are", "was", "what", "which", "how", "many", "much", "does", "do", "did", "can", "could", "please", "show", "tell", "me", "and", "in", "on", "with", "has", "have"]

    static func terms(_ text: String) -> Set<String> { Set(words(text)).subtracting(stopWords) }

    static func queryTerms(_ text: String) -> Set<String> {
        Set(queryWords(text)).subtracting(stopWords).subtracting(["my", "your", "our"])
    }

    private struct Alignment {
        let consumed: Set<String>
        let mass: Double
        let length: Int
    }

    /// Match each query token at most once, preferring exact matches. Sorting
    /// makes the bounded greedy typo alignment deterministic.
    private static func align(_ query: Set<String>, _ phrase: Set<String>) -> Alignment {
        let exact = query.intersection(phrase)
        var remaining = query.subtracting(exact)
        var targets = phrase.subtracting(exact)
        var consumed = exact
        var mass = Double(exact.count)
        let pairs = remaining.sorted().flatMap { q in
            targets.sorted().compactMap { t -> (String, String, Double)? in
                let similarity = wordSimilarity(q, t)
                return similarity > 0 ? (q, t, similarity) : nil
            }
        }.sorted { a, b in
            if a.2 != b.2 { return a.2 > b.2 }
            if a.0 != b.0 { return a.0 < b.0 }
            return a.1 < b.1
        }
        for (q, t, similarity) in pairs where remaining.contains(q) && targets.contains(t) {
            remaining.remove(q); targets.remove(t); consumed.insert(q); mass += similarity
        }
        return .init(consumed: consumed, mass: mass, length: phrase.count)
    }

    /// Choose one expression for each component. Ancestors are optional, and
    /// only an alignment that improves the similarity contributes. Unmatched
    /// local qualifiers remain in the denominator even for qualified queries.
    static func score(_ requested: Set<String>, entry: SBJAISemanticIndex.Entry) -> Double {
        guard !requested.isEmpty else { return 0 }
        let local = ([entry.primaryName] + entry.aliases + [entry.sourceName].compactMap { $0 }).map(terms).filter { !$0.isEmpty }
        let ancestors = entry.ancestorComponents.map { $0.names.map(terms).filter { !$0.isEmpty } }
        // Address incompleteness is the fraction of path positions still open.
        let openFraction = Double(entry.memberPositions.count) / Double(max(1, entry.path.count))
        func similarity(_ mass: Double, _ length: Int) -> Double {
            2 * mass / (Double(requested.count + length) + openFraction)
        }
        var best = 0.0
        for phrase in local {
            let initial = align(requested, phrase)
            var remaining = requested.subtracting(initial.consumed)
            var mass = initial.mass
            var length = initial.length
            var available = Array(ancestors.indices)
            while !remaining.isEmpty {
                var choice: (Int, Alignment)?
                var improvement = similarity(mass, length)
                for index in available {
                    for alternative in ancestors[index] {
                        let match = align(remaining, alternative)
                        let candidate = similarity(mass + match.mass, length + match.length)
                        if candidate > improvement {
                            improvement = candidate
                            choice = (index, match)
                        }
                    }
                }
                guard let (index, match) = choice else { break }
                available.removeAll { $0 == index }
                remaining.subtract(match.consumed)
                mass += match.mass
                length += match.length
            }
            best = max(best, similarity(mass, length))
        }
        // Descriptions are a separate, diffuse evidence channel, not extra
        // aliases. Normalize exact token overlap by both vocabulary sizes,
        // including local nomenclature as context. No prose-derived score floor.
        let description = terms(entry.descriptions.joined(separator: " "))
        let localVocabulary = local.reduce(into: Set<String>()) { $0.formUnion($1) }
        let context = description.union(localVocabulary)
        if !context.isEmpty {
            let prose = Double(requested.intersection(description).count) / Double(requested.count) / Double(context.count)
            best = max(best, prose)
        }
        return best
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
            // Bounded complementary evidence: continuous, monotonic, and
            // preserving exact lexical matches without a similarity cutoff.
            let total = baseline.lexical + (1 - baseline.lexical) * similarity
            return .init(total: total, lexical: baseline.lexical, embedding: similarity)
        }
    }
}
