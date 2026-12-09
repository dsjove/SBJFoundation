import Foundation

/// A scenario owns a fresh disposable document. Its turns share one assistant.
public struct SBJAIEvaluationScenario: Sendable, Codable {
    public let id: String
    public let turns: [SBJAIEvaluationCase]
    public let expectations: [String: SBJAIEvaluationEvidenceExpectation]
    public init(id: String, turns: [SBJAIEvaluationCase], expectations: [String: SBJAIEvaluationEvidenceExpectation] = [:]) {
        self.id = id; self.turns = turns; self.expectations = expectations
    }
}

/// The factory can supply any native or external backend. It must create a fresh
/// assistant and disposable document for each scenario; never persist mutations.
@MainActor
public struct SBJAIEvaluationConfiguration {
    public let model: String
    public let reasoning: String
    public let matching: String
    public let makeAssistant: @MainActor (SBJAIEvaluationScenario) async throws -> (any SBJAssistantCoordinating & SBJAssistantPresenting)?
    public init(model: String, reasoning: String, matching: String,
                makeAssistant: @escaping @MainActor (SBJAIEvaluationScenario) async throws -> (any SBJAssistantCoordinating & SBJAssistantPresenting)?) {
        self.model = model; self.reasoning = reasoning; self.matching = matching
        self.makeAssistant = makeAssistant
    }
}

public struct SBJAIEvaluationMatrixReport: Sendable, Codable {
    public struct Configuration: Sendable, Codable, Equatable {
        public let model: String
        public let reasoning: String
        public let matching: String
    }
    public struct Run: Sendable, Codable {
        public let configuration: Configuration
        public let repetition: Int
        public let scenario: String
        public let results: [SBJAIEvaluationResult]
        public let checks: [SBJAIEvaluationMatrixCheck]
        public let error: String?
        public let seconds: Double
    }
    public struct Summary: Sendable, Codable {
        public let configuration: Configuration
        public let plannedTurns: Int
        public let observedTurns: Int
        public let completedTurns: Int
        public let executionMatches: Int
        public let answerChecks: Int
        public let answerMatches: Int
        public let assessmentCounts: [String: Int]
        public let hostGenerationCalls: Int
        public let instrumentedTurns: Int
        public let measuredPromptTokens: Int
        public let measuredPromptCalls: Int
        public let meanObservedSeconds: Double?
    }
    public internal(set) var summaries: [Summary]
    mutating func refreshSummaries() {
        let planned = scenarios.reduce(0) { $0 + $1.turns.count } * repetitions
        var output: [Summary] = []
        for configuration in configurations {
            let selected = runs.filter { $0.configuration == configuration }
            let turns: [SBJAIEvaluationResult] = selected.flatMap { $0.results }
            let checks: [SBJAIEvaluationMatrixCheck] = selected.flatMap { $0.checks }
            let calls: [SBJAIEvaluationInferenceCall] = turns.flatMap { $0.metrics?.inferenceCalls ?? [] }
            let tokens = calls.compactMap { $0.promptTokens }
            let completed = turns.filter { $0.status == "completed" }.count
            let executionMatches = checks.filter { $0.executionMatched }.count
            let answerChecks = checks.compactMap { $0.answerMatched }.count
            let answerMatches = checks.filter { $0.answerMatched == true }.count
            let assessments = Dictionary(grouping: checks, by: { $0.assessment.rawValue }).mapValues { $0.count }
            let instrumented = turns.filter { $0.metrics?.inferenceCalls != nil }.count
            let mean: Double? = turns.isEmpty ? nil : turns.reduce(0.0) { $0 + $1.seconds } / Double(turns.count)
            output.append(Summary(configuration: configuration, plannedTurns: planned, observedTurns: turns.count,
                completedTurns: completed, executionMatches: executionMatches, answerChecks: answerChecks,
                answerMatches: answerMatches, assessmentCounts: assessments, hostGenerationCalls: calls.count,
                instrumentedTurns: instrumented, measuredPromptTokens: tokens.reduce(0, +),
                measuredPromptCalls: tokens.count, meanObservedSeconds: mean))
        }
        summaries = output
    }
    public let operatingSystem: String
    public let configurations: [Configuration]
    public let scenarios: [SBJAIEvaluationScenario]
    public let repetitions: Int
    public internal(set) var runs: [Run]
    public internal(set) var stoppedReason: String?
}

extension SBJAIEvaluation {
    /// Serial comparison on identical scenarios. A timeout stops the matrix:
    /// a cancelled provider request may still be unwinding. Checkpoint after each
    /// scenario so partial evidence survives an interrupted benchmark.
    @MainActor
    public static func matrix(configurations: [SBJAIEvaluationConfiguration], scenarios: [SBJAIEvaluationScenario],
                              repetitions: Int, timeoutPerTurn: Duration,
                              progress: @MainActor (String) -> Void,
                              checkpoint: @MainActor (SBJAIEvaluationMatrixReport) throws -> Void) async throws -> SBJAIEvaluationMatrixReport {
        let count = max(1, min(10, repetitions))
        @MainActor
        func label(_ config: SBJAIEvaluationConfiguration) -> SBJAIEvaluationMatrixReport.Configuration {
            .init(model: config.model, reasoning: config.reasoning, matching: config.matching)
        }
        var report = SBJAIEvaluationMatrixReport(summaries: [], operatingSystem: ProcessInfo.processInfo.operatingSystemVersionString, configurations: configurations.map { label($0) }, scenarios: scenarios,
            repetitions: count, runs: [], stoppedReason: nil)
        report.refreshSummaries()
        try checkpoint(report)
        for repetition in 1...count {
            let ordered = repetition.isMultiple(of: 2) ? Array(configurations.reversed()) : configurations
            for config in ordered {
                for scenario in scenarios {
                    try Task.checkCancellation()
                    progress("Starting \(config.model) / \(config.reasoning) / \(config.matching) / repetition \(repetition) / \(scenario.id)")
                    let started = ContinuousClock.now
                    var results: [SBJAIEvaluationResult] = []
                    var error: String?
                    do {
                        if let assistant = try await config.makeAssistant(scenario) {
                            results = try await conversation(scenario.turns, assistant: assistant, timeoutPerTurn: timeoutPerTurn)
                        } else { error = "Unsupported model or backend" }
                    } catch is CancellationError { throw CancellationError() }
                    catch let failure { error = String(describing: failure) }
                    report.runs.append(.init(configuration: label(config), repetition: repetition, scenario: scenario.id,
                        results: results, checks: results.compactMap { result in
                            scenario.expectations[result.id].map { SBJAIEvaluationMatrixCheck(result: result, expectation: $0) }
                        }, error: error, seconds: seconds(started.duration(to: .now))))
                    if results.contains(where: { $0.status == "timeout" }) {
                        report.stoppedReason = "Timeout; outstanding provider request may still be running."
                    }
                    report.refreshSummaries()
                    try checkpoint(report)
                    progress("Finished \(scenario.id): \(results.map(\.status)) \(error ?? "")")
                    if report.stoppedReason != nil { return report }
                    // Do not repeatedly attempt an unavailable model configuration.
                    if error != nil || results.contains(where: { $0.status == "unavailable" }) { break }
                }
            }
        }
        return report
    }
}
