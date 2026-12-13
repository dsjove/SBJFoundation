#if canImport(NaturalLanguage) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import NaturalLanguage

/// One actor owns the non-Sendable Apple model. Never access a single
/// NLEmbedding concurrently. Cache declaration and realized-address representations, never user queries.
public actor SBJAIAppleSentenceEmbedding: SBJAIEmbeddingProvider {
    public static let shared = SBJAIAppleSentenceEmbedding()
    private var model: NLEmbedding?
    private var cache: [String: [Double]] = [:]
    private let maximumCachedVectors = 4096
    private init() {}

    public func prepare() async throws {
        try Task.checkCancellation()
        if model == nil { model = NLEmbedding.sentenceEmbedding(for: .english) }
    }

    public func similarities(query: String, documents: [String]) async throws -> [Double?] {
        try await prepare()
        guard let model, let queryVector = Self.normalized(model.vector(for: query)) else {
            return Array(repeating: nil, count: documents.count)
        }
        var results: [Double?] = []
        results.reserveCapacity(documents.count)
        for document in documents {
            try Task.checkCancellation()
            let vector: [Double]?
            if let cached = cache[document] { vector = cached }
            else {
                vector = Self.normalized(model.vector(for: document))
                if let vector, cache.count < maximumCachedVectors { cache[document] = vector }
            }
            guard let vector, vector.count == queryVector.count else { results.append(nil); continue }
            let cosine = zip(vector, queryVector).reduce(0.0) { $0 + $1.0 * $1.1 }
            results.append(cosine.isFinite ? max(0, min(1, cosine)) : nil)
        }
        return results
    }

    private static func normalized(_ vector: [Double]?) -> [Double]? {
        guard let vector, !vector.isEmpty, vector.allSatisfy(\.isFinite) else { return nil }
        let norm = sqrt(vector.reduce(0.0) { $0 + $1 * $1 })
        guard norm.isFinite, norm > 0 else { return nil }
        return vector.map { $0 / norm }
    }
}
#endif
