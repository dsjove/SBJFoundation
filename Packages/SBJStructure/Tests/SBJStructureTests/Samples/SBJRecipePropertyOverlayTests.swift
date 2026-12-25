import Testing
import SBJLocalization
@testable import SBJStructure

@Test func ovenOverlayPreservesStructureAndReadsFeedback() throws {
    let cooking = SBJStructureSampleLiveCooking()
    let oven = cooking.ovenTemperature
    let overlay = SBJStructureSampleOvenTemperature.propertyOverlay
    #expect(SBJStructuralType.isAtomic(type(of: oven)))
    #expect(overlay.readMetadata?.sourceName == "observedTemperature")
    #expect(overlay.writeMetadata?.sourceName == "targetTemperature")
    #expect(
        ObjectIdentifier(overlay.valueType) ==
        ObjectIdentifier(Double.self)
    )
    guard case .unavailable = try oven.readOverlay() else { Issue.record("Expected unavailable feedback"); return }
    oven.observedTemperature = 160
    let erased: any SBJStructuralPropertyOverlay = oven
    guard case .value(let value) = try erased.readOverlay() else { Issue.record("Expected feedback"); return }
    #expect(value as? Double == 160)
    #expect(oven.targetTemperature == 180)
}

@Test func ovenOverlayUsesProspectiveTransaction() throws {
    let oven = SBJStructureSampleLiveCooking().ovenTemperature
    let overlay = SBJStructureSampleOvenTemperature.propertyOverlay
    let revision = SBJStructuralDocumentRevision(documentID: "oven", revision: 1)
    let transaction = try overlay.transaction(owner: oven, valueType: Double.self,
        revision: { revision }, authorize: { _ in .automatic })
    #expect(throws: SBJValidationError.self) { try transaction.stage(300, expected: revision) }
    #expect(oven.requestCount == 0)
    oven.available = false
    #expect(throws: SBJValidationError.self) { try transaction.stage(220, expected: revision) }
    #expect(oven.requestCount == 0)
    oven.available = true
    guard case .applied = try transaction.stage(220, expected: revision) else { Issue.record("Expected assignment"); return }
    #expect(oven.targetTemperature == 220)
    #expect(oven.requestCount == 1)
    guard case .unavailable = try oven.readOverlay() else { Issue.record("Assignment is not feedback"); return }
}

@Test func ovenOverlayReviewAndReadOnly() throws {
    let oven = SBJStructureSampleLiveCooking().ovenTemperature
    let revision = SBJStructuralDocumentRevision(documentID: "oven", revision: 1)
    let overlay = SBJStructureSampleOvenTemperature.propertyOverlay
    let transaction = try overlay.transaction(owner: oven, valueType: Double.self, revision: { revision })
    guard case .awaitingReview(let proposal) = try transaction.stage(200, expected: revision) else { Issue.record("Expected review"); return }
    #expect(oven.requestCount == 0)
    _ = try transaction.resolve(proposal.id, decision: .approve)
    #expect(oven.requestCount == 1)
    let readOnly = SBJPropertyOverlay<SBJStructureSampleOvenTemperature>(read: \.observedTemperature)
    #expect(readOnly.writeMetadata == nil)
    #expect(throws: SBJProspectiveTransactionError.self) { try readOnly.precheck(200.0) }
    #expect(throws: SBJProspectiveTransactionError.self) {
        try overlay.transaction(owner: oven, valueType: Int.self, revision: { revision })
    }
}
