import Foundation
import Testing
import SBJStructure
@testable import SBJStructuredAI

@Suite("Evaluation metrics")
struct SBJAIEvaluationTests {
    @Test func retrievalRanksAndMisses() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let cases: [SBJAIRetrievalEvaluationCase] = [
            .init(id: "alias", query: "record level", expectedPaths: [["Experience level"]]),
            .init(id: "miss", query: "zzzxxyyy", expectedPaths: [["Experience level"]]),
            .init(id: "unknown", query: "zzzxxyyy", expectedPaths: [])
        ]
        let results = try await SBJAIEvaluation.retrieval(index: snapshot.semanticIndex, cases: cases, strategy: SBJTestSemanticMatching(paths: [], responses: ["record level": [["Experience level"]]]))
        #expect(results.count == 3)
        #expect(results[0].rank == 1)
        #expect(results[0].hitAt1 && results[0].hitAt3 && results[0].hitAt5)
        #expect(results[0].reciprocalRank == 1)
        #expect(results[1].rank == nil)
        #expect(results[1].reciprocalRank == 0)
        let data = try JSONEncoder().encode(results)
        #expect(try JSONDecoder().decode([SBJAIRetrievalEvaluationResult].self, from: data).count == 3)
        let summary = SBJAIRetrievalEvaluationSummary(results: results)
        #expect(summary.positiveCases == 2)
        #expect(summary.unknownCases == 1)
        #expect(summary.hitsAt1 == 1)
        #expect(summary.correctRejections == 1)
        #expect(summary.meanReciprocalRank == 0.5)
    }

    #if DEBUG
    @Test func pairedCanonicalSampleRetrieval() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let cases: [SBJAIRetrievalEvaluationCase] = [
            .init(id: "alias", query: "topping", expectedPaths: [["Finishing ingredient"]]),
            .init(id: "unknown", query: "zzzxxyyy", expectedPaths: [])
        ]
        let results = try await SBJAIEvaluation.retrieval(index: snapshot.semanticIndex, cases: cases, strategy: SBJTestSemanticMatching(paths: [], responses: ["topping": [["Finishing ingredient"]]]))
        #expect(results[0].rank == 1)
        #expect(results[1].matchesExpectation)
        // Use identical measured results for a controlled comparison; this is
        // not a claim about hybrid embedding performance.
        let comparison = SBJAIEvaluationComparison(baseline: "a", candidate: "b", runs: [], retrievalRuns: [
            .init(repetition: 1, strategy: "a", results: results),
            .init(repetition: 1, strategy: "b", results: results),
            .init(repetition: 2, strategy: "b", results: results)
        ])
        #expect(comparison.retrieval.count == 2)
        #expect(comparison.unmatchedRetrievalCases == 2)
        #expect(comparison.retrieval.allSatisfy { $0.secondsDelta == 0 && $0.baselineMatched && $0.candidateMatched })
        let data = try JSONEncoder().encode(comparison)
        let decoded = try JSONDecoder().decode(SBJAIEvaluationComparison.self, from: data)
        #expect(decoded.retrieval.count == 2)
    }
    #endif

    @Test func traceKeepsTypedPath() async throws {
        let trace = SBJAIToolTrace()
        let value = try await trace.record(name: "readValue", arguments: "opaque", keyPath: ["A", "B.C"]) { "value" }
        #expect(value == "value")
        let entry = try #require(trace.observations(attempt: 2).first)
        #expect(entry.attempt == 2)
        #expect(entry.keyPath == ["A", "B.C"])
        #expect(entry.outcome == "returned: value")
        #expect(entry.seconds != nil)
    }
}
