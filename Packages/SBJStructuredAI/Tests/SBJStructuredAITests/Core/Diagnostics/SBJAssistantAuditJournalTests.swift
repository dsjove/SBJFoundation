import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Retained communication audit")
@MainActor
struct SBJAssistantAuditJournalTests {
    @Test func successfulTurnSurvivesLaterTurnsAndSameDocumentRevision() throws {
        let journal = SBJAssistantAuditJournal()
        let first = UUID(), second = UUID()
        journal.bind("document")
        journal.begin(id: first, expression: "Change value", revision: 1, provider: "Test", strategy: "guided", build: "build")
        journal.capture(first, diagnostics: ["Instruction", "Prompt", "Actor proposed actual differences"], transcript: nil, status: "proposal")
        journal.event(first, "Human approved", status: "applied")
        journal.bind("document")
        journal.begin(id: second, expression: "Read value", revision: 2, provider: "Test", strategy: "guided", build: "build")
        journal.capture(second, diagnostics: ["Actual read result"], transcript: nil, status: "read")
        #expect(journal.turns.map(\.id) == [first, second])
        #expect(journal.turns.map(\.status) == ["applied", "read"])
        #expect(journal.turns[0].diagnostics == ["Instruction", "Prompt", "Actor proposed actual differences"])
        #expect(journal.turns[0].exportText.contains("Human approved"))
        let data = try JSONEncoder().encode(journal.turns)
        #expect(try JSONDecoder().decode([SBJAssistantAuditTurn].self, from: data) == journal.turns)
    }

    @Test func lateEventsAreCorrelatedAndCannotRecreateDiscardedRecords() {
        let journal = SBJAssistantAuditJournal()
        let first = UUID(), second = UUID()
        journal.bind("first document")
        journal.begin(id: first, expression: "Command", revision: 1, provider: "Test", strategy: "guided", build: "build")
        journal.begin(id: second, expression: "Read", revision: 1, provider: "Test", strategy: "guided", build: "build")
        journal.event(first, "Acknowledgment", status: "command acknowledged")
        #expect(journal.turns[0].status == "command acknowledged")
        #expect(journal.turns[1].events.isEmpty)
        journal.bind("other document")
        journal.event(first, "Late result", status: "applied")
        journal.capture(second, diagnostics: ["Late result"], transcript: nil, status: "read")
        #expect(journal.turns.isEmpty)
        journal.bind("first document")
        #expect(journal.turns.isEmpty)
        journal.reset()
        #expect(journal.documentID == nil)
    }

    @Test func commandObservationDoesNotDispatchOrAuthorize() throws {
        let journal = SBJAssistantAuditJournal()
        let id = UUID()
        journal.bind("document")
        journal.begin(id: id, expression: "Start", revision: 1, provider: "Test", strategy: "guided", build: "build")
        var dispatchCount = 0
        var completion: SBJAICommandHandler.Completion?
        let executor = SBJAICommandExecution(handler: .init(resolve: { _ in .init(name: "Start", target: "device") }, validate: { _ in }, authorize: { _ in true }, dispatch: { _, result in
            dispatchCount += 1
            completion = result
        }), timeout: .seconds(30))
        let selection = SBJAICommandSelection(id: id, documentID: "document", revision: 1, declarationPath: ["Start"], resolvedPath: ["Start"], receiverIdentityPath: [], receiverIsPositional: false, parameterNames: [], arguments: Data("[]".utf8))
        try executor.propose(selection, isCurrent: { true })
        executor.observeAudit(id: id) { text, status in journal.event(id, text, status: status) }
        #expect(dispatchCount == 0)
        #expect(journal.turns.last?.status == "commandProposal")
        try executor.approve(id: id)
        #expect(dispatchCount == 1)
        #expect(journal.turns.last?.status == "command awaiting acknowledgment")
        executor.stopWaiting(id: id)
        #expect(journal.turns.last?.status == "command uncertain")
        let acknowledge = try #require(completion)
        acknowledge(.executed("Confirmed"))
        #expect(journal.turns.last?.status == "command acknowledged")
        #expect(journal.turns.last?.events.contains { $0.contains("Confirmed") } == true)
        #expect(dispatchCount == 1)
    }
}
