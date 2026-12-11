import Foundation

/// Historical references, not current document evidence or authorization to edit.
public struct SBJAIGuidedConversation: Sendable, Equatable {
    public struct Turn: Codable, Sendable, Equatable {
        public enum Status: String, Codable, Sendable {
            case read, clarification, response, denied, proposed, commandProposed, applied, rejected, discarded, approvalFailed
        }
        public let id: UUID
        public let revision: Int
        public let expression: String
        public let action: SBJAIReasoningDecision.Action?
        public let declarationPath: [String]
        public let resolvedPath: [String]
        public let selectors: [SBJAIReasoningDecision.Selector]
        public let purpose: String
        public let evidence: String
        public let answer: String
        public internal(set) var status: Status
        public internal(set) var dispositionRevision: Int?
    }

    public private(set) var turns: [Turn] = []
    public private(set) var omittedTurns = 0
    public init() {}

    // Deterministic condensation: drop oldest complete records rather than ask
    // a model to rewrite history, which could invent values or approvals.
    mutating func append(id: UUID, revision: Int, expression: String,
                         decision: SBJAIReasoningDecision?, path: [String], evidence: String,
                         answer: String, status: Turn.Status) {
        let turn = Turn(id: id, revision: revision, expression: Self.short(expression, limit: 360),
            action: decision?.action, declarationPath: decision?.path ?? [], resolvedPath: [.read, .proposed, .denied].contains(status) ? path : [],
            selectors: decision?.selectors ?? [], purpose: Self.short(decision?.detail ?? "", limit: 160),
            evidence: Self.short(evidence, limit: 300), answer: Self.short(answer, limit: 300),
            status: status, dispositionRevision: nil)
        turns.append(turn)
        while turns.count > 4 || encodedTurns.utf8.count > 2400 {
            guard !turns.isEmpty else { break }
            turns.removeFirst()
            omittedTurns += 1
        }
    }

    mutating func finishProposal(id: UUID, status: Turn.Status, revision: Int?) {
        guard let index = turns.lastIndex(where: { $0.id == id && $0.status == .proposed }) else { return }
        turns[index].status = status
        turns[index].dispositionRevision = revision
        while !turns.isEmpty && encodedTurns.utf8.count > 2400 {
            turns.removeFirst()
            omittedTurns += 1
        }
    }

    private static func short(_ text: String, limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) + "…" : text
    }
    private var encodedTurns: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(turns) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }
    /// Bounded, structured context. All historical values may be stale.
    public var promptData: String {
        guard !turns.isEmpty || omittedTurns > 0 else { return "" }
        return "Historical conversation (\(omittedTurns) older turns omitted; not current evidence):\n" + encodedTurns
    }
    /// Reference-only projection for synthesis of a fresh document read.
    /// Keep the conversation's identity, paths and dispositions, but omit the
    /// old read results and generated answers. The stored history is unchanged.
    /// Earlier expressions remain reference data; generated purposes are also
    /// omitted because they may contain speculative claims or complete answers.
    public var synthesisContext: Self {
        var context = self
        context.turns = turns.map { turn in
            Turn(id: turn.id, revision: turn.revision, expression: turn.expression,
                 action: turn.action, declarationPath: turn.declarationPath,
                 resolvedPath: turn.resolvedPath, selectors: turn.selectors,
                 purpose: "", evidence: "", answer: "", status: turn.status,
                 dispositionRevision: turn.dispositionRevision)
        }
        return context
    }

    /// Interpretation retains the prior conversational answers, but not speculative plans.
    var interpretationContext: Self {
        var context = self
        context.turns = turns.map { turn in
            Turn(id: turn.id, revision: turn.revision, expression: turn.expression,
                 action: turn.action, declarationPath: turn.declarationPath,
                 resolvedPath: turn.resolvedPath, selectors: turn.selectors,
                 purpose: "", evidence: turn.evidence, answer: turn.answer,
                 status: turn.status, dispositionRevision: turn.dispositionRevision)
        }
        return context
    }

    var preferredPaths: [[String]] {
        Array(turns.reversed().filter { !$0.declarationPath.isEmpty && !$0.resolvedPath.isEmpty }.prefix(2).map(\.declarationPath))
    }
}
