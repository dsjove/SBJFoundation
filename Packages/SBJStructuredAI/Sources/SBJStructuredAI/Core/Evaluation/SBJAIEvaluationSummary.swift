import Foundation

/// Aggregate metrics retain their denominators. Unknown queries do not count
/// as misses in the positive-query recall measurements.
public struct SBJAIRetrievalEvaluationSummary: Sendable, Codable {
    public let positiveCases: Int
    public let unknownCases: Int
    public let hitsAt1: Int
    public let hitsAt3: Int
    public let hitsAt5: Int
    public let correctRejections: Int
    public let meanReciprocalRank: Double?
    public let meanSeconds: Double?
    public let embeddingEvidenceCases: Int

    public init(results: [SBJAIRetrievalEvaluationResult]) {
        let positive = results.filter { !$0.expectsNoCandidates }
        let unknown = results.filter(\.expectsNoCandidates)
        positiveCases = positive.count
        unknownCases = unknown.count
        hitsAt1 = positive.filter(\.hitAt1).count
        hitsAt3 = positive.filter(\.hitAt3).count
        hitsAt5 = positive.filter(\.hitAt5).count
        correctRejections = unknown.filter { $0.candidates.isEmpty }.count
        meanReciprocalRank = positive.isEmpty ? nil : positive.reduce(0) { $0 + $1.reciprocalRank } / Double(positive.count)
        meanSeconds = results.isEmpty ? nil : results.reduce(0) { $0 + $1.seconds } / Double(results.count)
        embeddingEvidenceCases = results.filter { $0.candidates.contains { $0.embedding != nil } }.count
    }
}

public struct SBJAIEvaluationSummary: Sendable, Codable {
    public let cases: Int
    public let completed: Int
    public let statusCounts: [String: Int]
    public let toolChecks: Int
    public let toolMatches: Int
    public let answerChecks: Int
    public let answerMatches: Int
    public let proposalMatches: Int
    public let observedToolCalls: Int
    public let observedToolTurns: Int
    public let measuredPromptTokens: Int
    public let measuredPromptTurns: Int
    public let meanSeconds: Double?

    public init(results: [SBJAIEvaluationResult]) {
        cases = results.count
        completed = results.filter { $0.status == "completed" }.count
        statusCounts = Dictionary(grouping: results, by: \.status).mapValues(\.count)
        toolChecks = results.compactMap(\.toolMatched).count
        toolMatches = results.filter { $0.toolMatched == true && $0.status == "completed" }.count
        answerChecks = results.compactMap(\.answerMatched).count
        answerMatches = results.filter { $0.answerMatched == true && $0.status == "completed" }.count
        proposalMatches = results.filter { $0.proposalMatched && $0.status == "completed" }.count
        observedToolCalls = results.compactMap(\.toolCalls).reduce(0) { $0 + $1.count }
        observedToolTurns = results.compactMap(\.toolCalls).count
        let tokens = results.compactMap { $0.metrics?.promptTokens }
        measuredPromptTokens = tokens.reduce(0, +)
        measuredPromptTurns = tokens.count
        meanSeconds = results.isEmpty ? nil : results.reduce(0) { $0 + $1.seconds } / Double(results.count)
    }
}
