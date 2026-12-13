import Foundation

public struct SBJAISemanticScore: Sendable {
    public let total: Double
    /// Legacy wire metric retained for evaluation compatibility; built-in strategies return zero.
    public let lexical: Double
    public let embedding: Double?
    public init(total: Double, lexical: Double, embedding: Double?) {
        self.total = total; self.lexical = lexical; self.embedding = embedding
    }
}

/// A retrieval strategy is independent of the inference provider. Results must
/// correspond one-for-one to entries, in input order. Zero means no match.
/// Architecture: Semantic retrieval must delegate language processing to a
/// trained model/service. Ranking returned scores is permitted; handcrafted
/// linguistic preprocessing, lexical heuristics and fallback are not. Structural
/// discovery must remain usable without this service.
public protocol SBJAISemanticMatchingStrategy: Sendable {
    var name: String { get }
    func prepare() async throws
    func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore]
}

public extension SBJAISemanticMatchingStrategy {
    func prepare() async throws {}
}

/// Explicit absence of a semantic retrieval service. No linguistic fallback.
public struct SBJAINoSemanticMatching: SBJAISemanticMatchingStrategy {
    public init() {}
    public var name: String { "none" }
    public func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
        try Task.checkCancellation()
        return entries.map { _ in .init(total: 0, lexical: 0, embedding: nil) }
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

/// Semantic retrieval delegates the unchanged query and structural metadata to a trained service.
public struct SBJAIEmbeddingSemanticMatching: SBJAISemanticMatchingStrategy {
    public let embedding: any SBJAIEmbeddingProvider
    public let name: String
    public init(embedding: any SBJAIEmbeddingProvider, name: String) {
        self.embedding = embedding; self.name = name
    }

    /// Explicit opt-in to the Apple English sentence model where supported.
    public static var standard: any SBJAISemanticMatchingStrategy {
        #if canImport(NaturalLanguage) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        SBJAIEmbeddingSemanticMatching(embedding: SBJAIAppleSentenceEmbedding.shared, name: "apple-sentence")
        #else
        SBJAINoSemanticMatching()
        #endif
    }

    public func prepare() async throws { try await embedding.prepare() }

    @concurrent
    public func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
        let similarities = try await embedding.similarities(query: query, documents: entries.map(\.searchText))
        try Task.checkCancellation()
        guard similarities.count == entries.count else { throw SBJAISemanticSearchError.invalidScoreCount }
        return similarities.map { similarity in
            guard let similarity, similarity.isFinite, (0...1).contains(similarity) else {
                return .init(total: 0, lexical: 0, embedding: nil)
            }
            return .init(total: similarity, lexical: 0, embedding: similarity)
        }
    }
}
