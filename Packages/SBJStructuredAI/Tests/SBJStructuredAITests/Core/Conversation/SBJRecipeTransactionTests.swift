#if DEBUG
import SBJStructure
import Testing
@testable import SBJStructuredAI

@MainActor
struct SBJRecipeTransactionTests {
    @Test func computedScheduleReportsActualResultsAndApprovalPersistsCandidate() throws {
        let document = SBJAssistantDocument(id: "recipe", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        var saved: SBJStructureSampleModel?
        let transaction = SBJAssistantTransaction(snapshot: { document }, persist: { candidate, _, _, finish in
            saved = candidate
            finish(.success(()))
        })
        let ordinal = try #require(SBJStructureSampleModel.sbjProperties.firstIndex { $0.sourceName == "totalMinutes" })
        let summary = try transaction.stage(document: document, location: ["field:\(ordinal)"], replacement: -5,
            options: .all, encoding: SBJJSONSchemaStructuralEncoding())
        #expect(summary.changes.count == 3)
        #expect(summary.changes.contains { $0.oldValue == "55" && $0.proposedValue == "0" })
        #expect(summary.changes.allSatisfy { $0.proposedValue == "0" })
        #expect(document.content.totalMinutes == 55)
        #expect(saved == nil)
        transaction.approve { outcome in
            if case .applied = outcome {} else { Issue.record("Expected approved recipe") }
        }
        #expect(saved?.totalMinutes == 0)
        #expect(saved?.preparationMinutes == 0)
        #expect(saved?.cookingMinutes == 0)
    }

    @Test func isolationFailureCannotStage() throws {
        struct CopyFailure: Error {}
        let document = SBJAssistantDocument(id: "recipe", revision: 1, content: SBJStructureSampleModel(),
            isolation: .init { _ in throw CopyFailure() }, allowsEditing: true)
        let transaction = SBJAssistantTransaction(snapshot: { document }, persist: { _, _, _, _ in
            Issue.record("Invalid candidate must not persist")
        })
        let ordinal = try #require(SBJStructureSampleModel.sbjProperties.firstIndex { $0.sourceName == "servings" })
        #expect(throws: CopyFailure.self) {
            try transaction.stage(document: document, location: ["field:\(ordinal)"], replacement: 8,
                options: .all, encoding: SBJJSONSchemaStructuralEncoding())
        }
        #expect(transaction.summary == nil)
        #expect(document.content.servings == 4)
    }
}
#endif
