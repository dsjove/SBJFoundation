@testable import SBJStructuredAI

/// Test double for a trained service. The fixture supplies the result paths;
/// this double does not interpret language or derive a rank from nomenclature.
struct SBJTestSemanticMatching: SBJAISemanticMatchingStrategy {
    let rankedPaths: [[String]]
    let responses: [String: [[String]]]
    var name: String { "scripted" }

    init(paths: [[String]], responses: [String: [[String]]] = [:]) {
        rankedPaths = paths
        self.responses = responses
    }

    func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
        // An exact fixture request key selects a prerecorded response.
        let paths = responses[query] ?? rankedPaths
        return entries.map { entry in
            guard let rank = paths.firstIndex(of: entry.path) else { return .init(total: 0, lexical: 0, embedding: nil) }
            return .init(total: 1 / Double(rank + 1), lexical: 0, embedding: nil)
        }
    }
}
