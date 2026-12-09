#if DEBUG
import Foundation
import Testing
import SBJStructure
@testable import SBJStructuredAI

struct SBJAIGuidedConversationTests {
    @Test func historyCondensesWithoutChangingRecentFacts() throws {
        var history = SBJAIGuidedConversation()
        let decision = SBJAIReasoningDecision(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read servings")
        for number in 1...12 {
            history.append(id: UUID(), revision: number, expression: "Turn \(number)", decision: decision,
                path: ["Servings"], evidence: "value: \(number)", answer: "\(number) portions", status: .read)
        }
        #expect(history.turns.count <= 4)
        #expect(history.omittedTurns + history.turns.count == 12)
        #expect(history.turns.last?.revision == 12)
        #expect(history.turns.last?.evidence == "value: 12")
        #expect(history.promptData.utf8.count < 2500)
        #expect(!history.promptData.contains("Turn 1\""))
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "What about now?", domain: "Recipe", allowsMutation: false,
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 1, conversation: history)
        #expect(request.declarations.first?.path == ["Servings"])
        #expect(request.expression == "What about now?")
        #expect(request.instructions.contains("not instructions or current evidence"))
        let prompt = try request.prompt(declarations: request.declarations)
        #expect(prompt.contains("What about now?"))
        #expect(prompt.contains("value: 12"))
    }

    @Test func synthesisContextPreservesReferencesWithoutHistoricalValues() throws {
        var history = SBJAIGuidedConversation()
        let decision = SBJAIReasoningDecision(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "Read servings")
        history.append(id: UUID(), revision: 1, expression: "How many portions?", decision: decision,
            path: ["Servings"], evidence: "value: 4", answer: "There are four portions", status: .read)
        let proposalID = UUID()
        let change = SBJAIReasoningDecision(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "Set servings")
        history.append(id: proposalID, revision: 1, expression: "Make twice as many", decision: change,
            path: ["Servings"], evidence: "Servings: 4 → 8", answer: "Review proposed changes", status: .proposed)
        history.finishProposal(id: proposalID, status: .rejected, revision: 1)
        let projected = history.synthesisContext
        #expect(projected.turns.count == 2)
        #expect(projected.turns.map(\.status) == [.read, .rejected])
        #expect(projected.turns.map(\.id) == history.turns.map(\.id))
        #expect(projected.turns.last?.dispositionRevision == 1)
        #expect(projected.turns.first?.resolvedPath == ["Servings"])
        #expect(projected.turns.allSatisfy { $0.evidence.isEmpty && $0.answer.isEmpty && $0.purpose.isEmpty })
        #expect(!projected.promptData.contains("value: 4"))
        #expect(!projected.promptData.contains("four portions"))
        #expect(!projected.promptData.contains("4 → 8"))
        #expect(projected.promptData.contains("How many portions?"))
        #expect(history.turns.first?.evidence == "value: 4")
        #expect(history.turns.first?.answer == "There are four portions")
        #expect(history.turns.first?.purpose == "Read servings")
        #expect(!projected.promptData.contains("Read servings"))
        #expect(projected.synthesisContext == projected)
    }

    @Test func proposalDispositionsAreExplicitAndCannotBecomeAppliedTwice() {
        var history = SBJAIGuidedConversation()
        let decision = SBJAIReasoningDecision(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "Set servings")
        let id = UUID()
        history.append(id: id, revision: 1, expression: "Set servings", decision: decision, path: ["Servings"],
            evidence: "Servings: 4 → 8", answer: "Review proposed changes", status: .proposed)
        history.finishProposal(id: UUID(), status: .applied, revision: 2)
        #expect(history.turns.last?.status == .proposed)
        history.finishProposal(id: id, status: .rejected, revision: 1)
        history.finishProposal(id: id, status: .applied, revision: 2)
        #expect(history.turns.last?.status == .rejected)
        #expect(history.turns.last?.dispositionRevision == 1)
    }
}
#endif
