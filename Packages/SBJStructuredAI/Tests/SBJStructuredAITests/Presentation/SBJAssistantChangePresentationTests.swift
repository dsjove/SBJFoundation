import Testing
@testable import SBJStructuredAI

@Suite("Deterministic change receipt presentation")
struct SBJAssistantChangePresentationTests {
    private let parent = "Person / Associated Creatures / Pebble / Stat Block / Health"

    private func change(_ field: String, _ old: String, _ new: String, member: String = "item: 1") -> SBJFieldChangeSummary {
        .init(field: parent + " / " + field + " [" + member + "]", oldValue: old, proposedValue: new)
    }

    @Test func groupsSharedPathsWithoutDiscardingAnyChanges() {
        let changes = [change("Hit Points", "5", "7"), change("Missing Hit Points", "2", "0"),
                       change("Health Remaining (%)", "71.42857142857143", "100.0")]
        let result = SBJAssistantChangePresentation(.init(id: "review", changes: changes))
        #expect(result.groups.count == 1)
        #expect(result.groups.first?.parent == parent)
        #expect(result.groups.first?.memberAddress == "item: 1")
        #expect(result.groups.first?.rows.map(\.name) == ["Hit Points", "Missing Hit Points", "Health Remaining (%)"])
        #expect(result.groups.flatMap(\.rows).map(\.change) == changes)
    }

    @Test func doesNotMergeDistinctMembersOrReorderReceipts() {
        let changes = [change("Hit Points", "5", "7"), change("Hit Points", "1", "2", member: "item: 2"),
                       change("Missing Hit Points", "2", "0")]
        let result = SBJAssistantChangePresentation(.init(id: "review", changes: changes))
        #expect(result.groups.count == 3)
        #expect(result.groups.flatMap(\.rows).map(\.change) == changes)
    }

    @Test func leavesNonMemberBracketsAndRootFieldsIntact() {
        let changes: [SBJFieldChangeSummary] = [.init(field: "Health [estimated]", oldValue: "1", proposedValue: "2"),
                                               .init(field: "Document", oldValue: "{}", proposedValue: "[]")]
        let result = SBJAssistantChangePresentation(.init(id: "review", changes: changes))
        #expect(result.groups.flatMap(\.rows).map(\.name) == ["Health [estimated]", "Document"])
        #expect(result.groups.flatMap(\.rows).map(\.change) == changes)
    }

    @Test func formatsOnlyLongDecimalsAndMarksApproximation() {
        #expect(SBJAssistantChangePresentation.displayValue("71.42857142857143") == "≈71.4286")
        #expect(SBJAssistantChangePresentation.displayValue("100.000000") == "100")
        #expect(SBJAssistantChangePresentation.displayValue("5") == "5")
        #expect(SBJAssistantChangePresentation.displayValue("100.0") == "100.0")
        #expect(SBJAssistantChangePresentation.displayValue("\"71.42857142857143\"") == "\"71.42857142857143\"")
        #expect(SBJAssistantChangePresentation.displayValue("{\"value\": 71.42857142857143}") == "{\"value\": 71.42857142857143}")
    }

    @Test func compactsOnlyTheMatchingPendingReceipt() {
        let row = change("Hit Points", "5", "7")
        let pending = SBJStructuralChangeSummary(id: "review", changes: [row])
        let intro = "Review the proposed changes before applying them."
        let text = intro + "\n\(row.field): 5 → 7"
        let message = SBJAssistantMessage(speaker: .assistant, text: text)
        #expect(SBJAssistantChangePresentation.messageText(message, pending: pending) == intro)
        #expect(SBJAssistantChangePresentation.messageText(message, pending: nil) == text)
        let extra = SBJAssistantMessage(speaker: .assistant, text: text + "\nExtra method result")
        #expect(SBJAssistantChangePresentation.messageText(extra, pending: pending) == extra.text)
        let error = SBJAssistantMessage(speaker: .error, text: text)
        #expect(SBJAssistantChangePresentation.messageText(error, pending: pending) == text)
    }
}
