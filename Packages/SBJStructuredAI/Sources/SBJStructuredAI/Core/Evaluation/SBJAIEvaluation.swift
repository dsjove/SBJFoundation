import Foundation

/// Local observations can contain document data. Export only explicitly.
public struct SBJAIEvaluationToolCall: Sendable, Codable {
    public let attempt: Int
    public let name: String
    public let keyPath: [String]?
    public let arguments: String
    public let outcome: String?
    public let seconds: Double?
}

/// Optional observation boundary; existing presentation implementations need not adopt it.
@MainActor
public protocol SBJAIEvaluationObserving: AnyObject {
    var evaluationToolCalls: [SBJAIEvaluationToolCall] { get }
    var evaluationMetrics: SBJAIEvaluationTurnMetrics { get }
}

/// Guided observations are separate from native tool invocations. The synthesized
/// answer excludes deterministic evidence, which is stored separately and
/// displayed in the UI only when diagnostics are enabled.
public struct SBJAIGuidedEvaluationObservation: Sendable, Codable {
    public let status: String
    public let decision: SBJAIReasoningDecision?
    public let resolvedPath: [String]
    public let evidence: String
    public let attempts: Int
    public let answer: String?
    public let executionSeconds: Double
    public let synthesisSeconds: Double?
}

public struct SBJAIEvaluationTurnMetrics: Sendable, Codable {
    public internal(set) var guided: SBJAIGuidedEvaluationObservation?
    public internal(set) var guidedDeadlineExpired: Bool?
    public internal(set) var inferenceCalls: [SBJAIEvaluationInferenceCall]?
    public internal(set) var questionTokens: Int?
    public internal(set) var promptTokens: Int?
    public internal(set) var retryPromptTokens: Int?
    public internal(set) var retrievalSeconds: Double?
    public internal(set) var retrievalCandidates: [SBJAISemanticIndex.Candidate]?
    public internal(set) var suppliedCandidates: [SBJAISemanticIndex.Candidate]?
    public init() {}
}

public enum SBJAIEvaluationContextMode: Sendable, Codable {
    case automatic, complete, outline(rootLimit: Int)
}

@MainActor
public protocol SBJAIEvaluationConfiguring: AnyObject {
    /// Configure only an inactive, disposable assistant before the first turn.
    func configureEvaluationContext(_ mode: SBJAIEvaluationContextMode) -> Bool
}

public enum SBJAIEvaluationError: Error {
    case assistantAlreadyActive, contextOverrideUnavailable
}

public struct SBJAIEvaluationCase: Sendable, Codable {
    public let id: String
    public let prompt: String
    public let expectedTool: String?
    public let expectedPath: [String]?
    public let expectedAnswer: String?
    public let expectsProposal: Bool
    public let expectedProposedChanges: [SBJAIEvaluationProposedChange]?
    public init(id: String, prompt: String, expectedTool: String?, expectedPath: [String]?, expectedAnswer: String?, expectsProposal: Bool, expectedProposedChanges: [SBJAIEvaluationProposedChange]? = nil) {
        self.id = id; self.prompt = prompt; self.expectedTool = expectedTool
        self.expectedPath = expectedPath; self.expectedAnswer = expectedAnswer; self.expectsProposal = expectsProposal
        self.expectedProposedChanges = expectedProposedChanges
    }
}

public struct SBJAIEvaluationResult: Sendable, Codable {
    public let id: String
    public let status: String
    public let testCase: SBJAIEvaluationCase
    public let requestedContext: SBJAIEvaluationContextMode
    public let response: String?
    public let toolCalls: [SBJAIEvaluationToolCall]?
    public let toolMatched: Bool?
    public let answerMatched: Bool?
    public let proposalMatched: Bool
    public let proposalFields: [String]
    public let proposedChanges: [SBJAIEvaluationProposedChange]
    public let metrics: SBJAIEvaluationTurnMetrics?
    public let provider: String?
    public let seconds: Double
    public let diagnostics: [String]
}

public struct SBJAIEvaluationProposedChange: Sendable, Codable, Equatable {
    public let field: String
    public let oldValue: String
    public let proposedValue: String
    public init(field: String, oldValue: String, proposedValue: String) {
        self.field = field; self.oldValue = oldValue; self.proposedValue = proposedValue
    }
}

public struct SBJAIRetrievalEvaluationCase: Sendable, Codable {
    public let id: String
    public let query: String
    public let expectedPaths: [[String]]
    public init(id: String, query: String, expectedPaths: [[String]]) {
        self.id = id; self.query = query; self.expectedPaths = expectedPaths
    }
}

public struct SBJAIRetrievalEvaluationResult: Sendable, Codable {
    public let id: String
    public let strategy: String
    public let candidates: [SBJAISemanticIndex.Candidate]
    public let rank: Int?
    public let expectsNoCandidates: Bool
    public var matchesExpectation: Bool { expectsNoCandidates ? candidates.isEmpty : rank != nil }
    public let seconds: Double
    public var hitAt1: Bool { rank == 1 }
    public var hitAt3: Bool { rank.map { $0 <= 3 } ?? false }
    public var hitAt5: Bool { rank.map { $0 <= 5 } ?? false }
    public var reciprocalRank: Double { rank.map { 1 / Double($0) } ?? 0 }
}

public enum SBJAIEvaluation {
    static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    /// Measures retrieval alone, without running an LLM. Preparation is excluded.
    public static func retrieval(index: SBJAISemanticIndex, cases: [SBJAIRetrievalEvaluationCase], strategy: any SBJAISemanticMatchingStrategy) async throws -> [SBJAIRetrievalEvaluationResult] {
        try await strategy.prepare()
        var results: [SBJAIRetrievalEvaluationResult] = []
        for item in cases {
            try Task.checkCancellation()
            let start = ContinuousClock.now
            let result = try await index.search(item.query, limit: 5, strategy: strategy)
            let rank = result.candidates.firstIndex { item.expectedPaths.contains($0.path) }.map { $0 + 1 }
            results.append(.init(id: item.id, strategy: result.strategy, candidates: result.candidates, rank: rank, expectsNoCandidates: item.expectedPaths.isEmpty, seconds: seconds(start.duration(to: .now))))
        }
        return results
    }

    /// Use a fresh assistant backed by a disposable document for each independent case.
    /// Never approves a proposal. `expectedAnswer` is a case-insensitive substring,
    /// not a semantic judgment; inspect the response and proposal fields as well.
    @MainActor
    public static func run(_ item: SBJAIEvaluationCase, assistant: any SBJAssistantCoordinating & SBJAssistantPresenting, timeout: Duration, contextMode: SBJAIEvaluationContextMode = .automatic) async throws -> SBJAIEvaluationResult {
        let results = try await conversation([item], assistant: assistant, timeoutPerTurn: timeout, contextMode: contextMode)
        return results[0]
    }

    /// Runs dependent turns in one session; stops after an unsuccessful turn.
    @MainActor
    public static func conversation(_ cases: [SBJAIEvaluationCase], assistant: any SBJAssistantCoordinating & SBJAssistantPresenting, timeoutPerTurn: Duration, contextMode: SBJAIEvaluationContextMode = .automatic) async throws -> [SBJAIEvaluationResult] {
        try Task.checkCancellation()
        guard !assistant.isActive else { throw SBJAIEvaluationError.assistantAlreadyActive }
        if let configuration = assistant as? any SBJAIEvaluationConfiguring {
            guard configuration.configureEvaluationContext(contextMode) else { throw SBJAIEvaluationError.contextOverrideUnavailable }
        } else if case .automatic = contextMode {} else { throw SBJAIEvaluationError.contextOverrideUnavailable }
        assistant.activate()
        defer {
            if assistant.isResponding { assistant.stop() }
            assistant.deactivate()
            _ = (assistant as? any SBJAIEvaluationConfiguring)?.configureEvaluationContext(.automatic)
        }
        var results: [SBJAIEvaluationResult] = []
        for item in cases {
            let result = try await runActive(item, assistant: assistant, timeout: timeoutPerTurn, contextMode: contextMode)
            results.append(result)
            if result.status != "completed" { break }
        }
        return results
    }

    @MainActor
    private static func runActive(_ item: SBJAIEvaluationCase, assistant: any SBJAssistantCoordinating & SBJAssistantPresenting, timeout: Duration, contextMode: SBJAIEvaluationContextMode) async throws -> SBJAIEvaluationResult {
        try Task.checkCancellation()
        let started = ContinuousClock.now
        let deadline = started.advanced(by: timeout)
        while !assistant.canSubmit && assistant.availabilityState == .preparing && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        let previous = Set(assistant.messages.map(\.id))
        var status = ContinuousClock.now >= deadline ? "timeout" : "unavailable"
        var submitted = false
        var proposals: [SBJStructuralChangeSummary] = []
        let inferenceRecorder = SBJAIEvaluationInferenceRecorder()
        if ContinuousClock.now < deadline && assistant.canSubmit && !item.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            SBJAIEvaluationInferenceRecorder.$current.withValue(inferenceRecorder) { assistant.submit(item.prompt) }
            submitted = true
            while assistant.isResponding && ContinuousClock.now < deadline {
                if let pending = assistant.pendingProposal {
                    proposals.append(pending)
                    assistant.reject()
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            if assistant.isResponding { assistant.stop(); status = "timeout" }
            else {
                // Guided execution can finish with a proposal awaiting review, without
                // a suspended native tool. Capture and reject it exactly once as well.
                if let pending = assistant.pendingProposal {
                    proposals.append(pending)
                    assistant.reject()
                }
                status = ContinuousClock.now >= deadline ? "timeout" : "completed"
            }
        }
        let messages = assistant.messages.filter { !previous.contains($0.id) }
        if status == "completed" && messages.contains(where: { $0.speaker == .error }) { status = "error" }
        let response = messages.last(where: { $0.speaker == .assistant })?.text
        if status == "completed" && response == nil { status = "noResponse" }
        let observer = submitted ? assistant as? any SBJAIEvaluationObserving : nil
        if observer?.evaluationMetrics.guidedDeadlineExpired == true { status = "timeout" }
        let calls = observer?.evaluationToolCalls
        let matched = observer?.evaluationMetrics.guided == nil ? item.expectedTool.flatMap { tool in calls.map { entries in entries.contains { $0.name == tool && (item.expectedPath == nil || $0.keyPath == item.expectedPath) } } } : nil
        let answerText: String?
        if let guided = observer?.evaluationMetrics.guided { answerText = guided.answer } else { answerText = response }
        var metrics = observer?.evaluationMetrics
        if !inferenceRecorder.calls.isEmpty {
            if metrics == nil { metrics = .init() }
            metrics?.inferenceCalls = inferenceRecorder.calls
        }
        let answer = item.expectedAnswer.map { expected in answerText?.range(of: expected, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        let changes = proposals.flatMap { $0.changes.map { SBJAIEvaluationProposedChange(field: $0.field, oldValue: $0.oldValue, proposedValue: $0.proposedValue) } }
        let proposalMatched = (!proposals.isEmpty) == item.expectsProposal && (item.expectedProposedChanges.map { $0 == changes } ?? true)
        return .init(id: item.id, status: status, testCase: item, requestedContext: contextMode, response: response, toolCalls: calls, toolMatched: matched, answerMatched: answer, proposalMatched: proposalMatched, proposalFields: changes.map(\.field), proposedChanges: changes, metrics: metrics, provider: assistant.availabilityProviderName, seconds: seconds(started.duration(to: .now)), diagnostics: submitted ? assistant.frameworkDiagnostics : [])
    }
}
