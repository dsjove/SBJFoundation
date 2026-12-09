import Foundation

/// Automatic checks are intentionally distinct from a semantic judgment.
public enum SBJAIEvaluationAssessment: String, Sendable, Codable {
    case checksPassed, checksFailed, incompleteEvidence, executionFailed, manualReview

    public init(result: SBJAIEvaluationResult) {
        guard result.status == "completed" else { self = .executionFailed; return }
        if !result.proposalMatched || result.toolMatched == false || result.answerMatched == false {
            self = .checksFailed; return
        }
        if (result.testCase.expectedTool != nil && result.toolMatched == nil) ||
            (result.testCase.expectedAnswer != nil && result.answerMatched == nil) {
            self = .incompleteEvidence; return
        }
        if result.testCase.expectedAnswer == nil && result.testCase.expectedProposedChanges == nil {
            self = .manualReview; return
        }
        self = .checksPassed
    }
}

/// A single configuration and repetition. Keep incomplete runs distinguishable.
public struct SBJAIEvaluationComparisonRun: Sendable, Codable {
    public let repetition: Int
    public let strategy: String
    public let context: String
    public let results: [SBJAIEvaluationResult]
    public init(repetition: Int, strategy: String, context: String, results: [SBJAIEvaluationResult]) {
        self.repetition = repetition; self.strategy = strategy; self.context = context; self.results = results
    }
}

public struct SBJAIRetrievalComparisonRun: Sendable, Codable {
    public let repetition: Int
    public let strategy: String
    public let results: [SBJAIRetrievalEvaluationResult]
    public init(repetition: Int, strategy: String, results: [SBJAIRetrievalEvaluationResult]) {
        self.repetition = repetition; self.strategy = strategy; self.results = results
    }
}

/// Paired differences compare identical case IDs in the same repetition and context.
/// Positive latency deltas mean the candidate took longer than the baseline.
public struct SBJAIEvaluationComparison: Sendable, Codable {
    public struct Pair: Sendable, Codable {
        public let repetition: Int
        public let context: String
        public let id: String
        public let baseline: SBJAIEvaluationAssessment
        public let candidate: SBJAIEvaluationAssessment
        public let secondsDelta: Double?
        public let toolCallsDelta: Int?
        public let promptTokensDelta: Int?
    }
    public struct RetrievalPair: Sendable, Codable {
        public let repetition: Int
        public let id: String
        public let baselineRank: Int?
        public let candidateRank: Int?
        public let baselineMatched: Bool
        public let candidateMatched: Bool
        public let candidateEmbeddingEvidence: Bool
        public let secondsDelta: Double
    }
    public let baselineStrategy: String
    public let candidateStrategy: String
    public let inference: [Pair]
    public let retrieval: [RetrievalPair]
    public let unmatchedInferenceCases: Int
    public let unmatchedRetrievalCases: Int

    public init(baseline: String, candidate: String, runs: [SBJAIEvaluationComparisonRun], retrievalRuns: [SBJAIRetrievalComparisonRun]) {
        baselineStrategy = baseline; candidateStrategy = candidate
        var pairs: [Pair] = []
        var unmatched = 0
        for run in runs where run.strategy == baseline {
            let other = runs.first { $0.strategy == candidate && $0.repetition == run.repetition && $0.context == run.context }
            for result in run.results {
                guard let match = other?.results.first(where: { $0.id == result.id && $0.testCase.prompt == result.testCase.prompt }) else { unmatched += 1; continue }
                let completed = result.status == "completed" && match.status == "completed"
                pairs.append(.init(repetition: run.repetition, context: run.context, id: result.id,
                    baseline: .init(result: result), candidate: .init(result: match),
                    secondsDelta: completed ? match.seconds - result.seconds : nil,
                    toolCallsDelta: completed ? Self.delta(result.toolCalls?.count, match.toolCalls?.count) : nil,
                    promptTokensDelta: completed ? Self.delta(result.metrics?.promptTokens, match.metrics?.promptTokens) : nil))
            }
        }
        for run in runs where run.strategy == candidate {
            let other = runs.first { $0.strategy == baseline && $0.repetition == run.repetition && $0.context == run.context }
            unmatched += run.results.filter { result in !(other?.results.contains { $0.id == result.id && $0.testCase.prompt == result.testCase.prompt } ?? false) }.count
        }
        inference = pairs; unmatchedInferenceCases = unmatched
        var retrievalPairs: [RetrievalPair] = []
        var missing = 0
        for run in retrievalRuns where run.strategy == baseline {
            let other = retrievalRuns.first { $0.strategy == candidate && $0.repetition == run.repetition }
            for result in run.results {
                guard let match = other?.results.first(where: { $0.id == result.id && $0.expectsNoCandidates == result.expectsNoCandidates }) else { missing += 1; continue }
                retrievalPairs.append(.init(repetition: run.repetition, id: result.id, baselineRank: result.rank, candidateRank: match.rank, baselineMatched: result.matchesExpectation, candidateMatched: match.matchesExpectation, candidateEmbeddingEvidence: match.candidates.contains { $0.embedding != nil }, secondsDelta: match.seconds - result.seconds))
            }
        }
        for run in retrievalRuns where run.strategy == candidate {
            let other = retrievalRuns.first { $0.strategy == baseline && $0.repetition == run.repetition }
            missing += run.results.filter { result in !(other?.results.contains { $0.id == result.id && $0.expectsNoCandidates == result.expectsNoCandidates } ?? false) }.count
        }
        retrieval = retrievalPairs; unmatchedRetrievalCases = missing
    }

    private static func delta(_ baseline: Int?, _ candidate: Int?) -> Int? {
        guard let baseline, let candidate else { return nil }
        return candidate - baseline
    }
}
