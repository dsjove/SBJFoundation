import Foundation
import Observation
import Testing
import SBJStructure
@testable import SBJStructuredAI

@MainActor
@Suite("Coordinator lifecycle components")
struct SBJAICoordinatorLifecycleTests {
    @Test func staleCompletionCannotFinishNewTurn() {
        let lifecycle = SBJAIRequestLifecycle()
        let old = lifecycle.begin()
        let oldID = lifecycle.turnID
        lifecycle.cancel()
        let current = lifecycle.begin()
        #expect(lifecycle.turnID != oldID)
        lifecycle.finish(old)
        #expect(lifecycle.isResponding)
        lifecycle.finish(current)
        #expect(!lifecycle.isResponding)
    }

    @Test func cancelledPreparationCannotClearReplacement() async throws {
        let preparation = SBJAISessionPreparation(modelIsPrepared: true)
        let old = preparation.start { _ in }
        preparation.cancel()
        let current = preparation.start { id in
            #expect(preparation.isCurrent(id))
        }
        do {
            try await old.value
            Issue.record("Cancelled preparation completed successfully")
        } catch is CancellationError {}
        try await current.value
        #expect(preparation.task == nil)
    }

    @Test func historyRetainsReferencesOnlyForSameDocument() {
        let history = SBJAIGuidedHistory()
        history.bind(to: "recipe-a")
        let id = UUID()
        history.conversation.append(id: id, revision: 1, expression: "Change servings", decision: nil,
                                    path: ["Servings"], evidence: "4", answer: "Review", status: .proposed)
        history.bind(to: "recipe-a")
        history.finishProposal(id: id, status: .applied, documentID: "recipe-a", revision: 2)
        #expect(history.conversation.turns.last?.dispositionRevision == 2)
        history.bind(to: "recipe-b")
        #expect(history.conversation.turns.isEmpty)
    }

    @Test func sessionInvalidationRetainsSnapshotUntilDocumentIsCleared() throws {
        let state = SBJAISessionState()
        let document = SBJAssistantDocument(id: "recipe", revision: 1, content: SBJStructureSampleModel(),
                                            isolation: .valueSemantic, allowsEditing: true)
        try state.bind(document: document, options: .all)
        state.sessionToolID = UUID()
        state.sessionInstructions = "Instructions"
        state.invalidateSession()
        #expect(state.sessionToolID == nil)
        #expect(state.structureContext != nil)
        #expect(state.sessionInstructions == "Instructions")
        state.clearDocument()
        #expect(state.structureContext == nil)
        #expect(state.sessionDocument == nil)
        #expect(state.sessionInstructions == nil)
    }
}
