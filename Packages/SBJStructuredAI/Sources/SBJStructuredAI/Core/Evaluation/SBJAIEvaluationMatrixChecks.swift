import Foundation

/// A strict execution check shared across orchestration strategies. Native paths
/// are submitted tool paths, not reconstructed semantic identities.
public struct SBJAIEvaluationEvidenceExpectation: Sendable, Codable {
    public let action: SBJAIReasoningDecision.Action
    public let guidedStatus: String
    public let guidedPath: [String]
    public let nativeTools: [String]
    public let nativePath: [String]
    public let exactEvidence: String?
    public let evidenceFragments: [String]
    /// Alternatives of required answer fragments; nil means manual review or proposal.
    public let answerAlternatives: [[String]]?

    public init(action: SBJAIReasoningDecision.Action, guidedStatus: String, guidedPath: [String],
                nativeTools: [String], nativePath: [String], exactEvidence: String?, evidenceFragments: [String],
                answerAlternatives: [[String]]?) {
        self.action = action; self.guidedStatus = guidedStatus; self.guidedPath = guidedPath
        self.nativeTools = nativeTools; self.nativePath = nativePath; self.exactEvidence = exactEvidence
        self.evidenceFragments = evidenceFragments; self.answerAlternatives = answerAlternatives
    }
}

public struct SBJAIEvaluationMatrixCheck: Sendable, Codable {
    public let id: String
    public let interpretationMatched: Bool?
    public let executionMatched: Bool
    public let responseMatched: Bool?
    public let answerMatched: Bool?
    public let proposalMatched: Bool
    public let assessment: SBJAIEvaluationAssessment

    public init(result: SBJAIEvaluationResult, expectation: SBJAIEvaluationEvidenceExpectation) {
        id = result.id
        let completed = result.status == "completed"
        proposalMatched = completed && result.proposalMatched
        let guided = result.metrics?.guided
        let exact = expectation.exactEvidence
        let fragments = expectation.evidenceFragments
        func matchesEvidence(_ text: String) -> Bool {
            (exact == nil || exact == text) && fragments.allSatisfy { text.contains($0) }
        }
        if let guided {
            let interpretation = guided.decision?.action == expectation.action && guided.resolvedPath == expectation.guidedPath
            interpretationMatched = interpretation
            executionMatched = completed && interpretation && guided.status == expectation.guidedStatus && proposalMatched && matchesEvidence(guided.evidence)
        } else {
            interpretationMatched = nil
            let calls = result.toolCalls ?? []
            let observed = calls.contains { call in
                guard expectation.nativeTools.contains(call.name), call.keyPath == expectation.nativePath,
                      let outcome = call.outcome, outcome.hasPrefix("returned: ") else { return false }
                return matchesEvidence(String(outcome.dropFirst("returned: ".count)))
            }
            executionMatched = completed && proposalMatched && observed
        }
        let text: String?
        if let guided { text = guided.answer } else { text = result.response }
        let response = expectation.answerAlternatives.map { alternatives in
            guard let text else { return false }
            let normalized = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            let tokens = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
            return alternatives.contains { required in
                !required.isEmpty && required.allSatisfy { fragment in
                    let needle = fragment.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                    return Int(needle) != nil ? tokens.contains(needle) : normalized.contains(needle)
                }
            }
        }
        responseMatched = response
        let executed = executionMatched
        answerMatched = response.map { executed && $0 }
        if !completed { assessment = .executionFailed }
        else if !executionMatched || answerMatched == false { assessment = .checksFailed }
        else if answerMatched == nil && !result.testCase.expectsProposal { assessment = .manualReview }
        else { assessment = .checksPassed }
    }
}
