import Testing
import SBJLocalization
@testable import SBJStructure

@Test func ovenOverlayPreservesStructureAndReadsFeedback() throws {
	let cooking = SBJStructureSampleLiveCooking()
	let oven = cooking.ovenTemperature
	let overlay = SBJStructureSampleOvenTemperature.propertyOverlay
	#expect(!SBJStructuralType.isAtomic(type(of: oven)))
	#expect(!SBJStructuralType.isAtomic(SBJStructureSampleOvenTemperature?.self))
	#expect(SBJStructuralType.isAtomic(type(of: oven), override: true))
	#expect(overlay.readMetadata?.sourceName == "observedTemperature")
	#expect(overlay.writeMetadata?.sourceName == "targetTemperature")
	#expect(ObjectIdentifier(overlay.valueType) == ObjectIdentifier(Double.self))
	guard case .unavailable = try oven.readOverlay() else { Issue.record("Expected unavailable feedback"); return }
	oven.observedTemperature = 160
	let erased: any SBJStructuralPropertyOverlay = oven
	guard case .value(let value) = try erased.readOverlay() else { Issue.record("Expected feedback"); return }
	#expect(value as? Double == 160)
	#expect(oven.targetTemperature == 180)
}

@Test func ovenOverlayDoesNotTruncateOwnerPossessions() {
	let cooking = SBJStructureSampleLiveCooking()
	let oven = cooking.ovenTemperature
	let expected = [
		["property:observedTemperature"],
		["property:targetTemperature"],
		["property:available"]
	]
	let structural = SBJStructuralTraversal.descendants(in: oven, options: .all).map(\.identityPath)
	let compact = SBJStructuralTraversal.descendants(in: oven, options: [.all, .semanticPossession]).map(\.identityPath)
	let nested = SBJStructuralTraversal.descendants(in: cooking, options: [.all, .semanticPossession]).map(\.identityPath)
	for path in expected {
		#expect(structural.contains(path))
		#expect(compact.contains(path))
		#expect(nested.contains(["property:ovenTemperature"] + path))
	}
	#expect(compact == structural)
	// Explicit atomic presentation remains available independently of the overlay.
	let collapsed = SBJStructuralValueWalker.children(
		of: oven, identityPath: [], locationPath: [], displayPath: [],
		isPositional: false, ancestorsWritable: true, atomicOverride: true,
		options: [.all, .semanticPossession]
	)
	let inspected = SBJStructuralValueWalker.children(
		of: oven, identityPath: [], locationPath: [], displayPath: [],
		isPositional: false, ancestorsWritable: true, atomicOverride: true,
		options: .all
	)
	#expect(collapsed.isEmpty)
	#expect(inspected.map(\.identityPath) == structural)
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

@Test func valueAndChildCapabilitiesAreIndependent() throws {
	let cooking = SBJStructureSampleLiveCooking()
	let oven = SBJStructuralType.valueCapabilities(of: SBJStructureSampleOvenTemperature.self, options: .all)
	#expect(oven.hasValue && oven.hasChildren && !oven.isAtomic)
	let valueType = try #require(oven.valueType)
	#expect(ObjectIdentifier(valueType) == ObjectIdentifier(Double.self))
	let overlay = try #require(oven.propertyOverlay)
	#expect(overlay.readSource == "observedTemperature")
	#expect(overlay.writeSource == "targetTemperature")
	let atomic = SBJStructuralType.valueCapabilities(of: UnitValue<LengthUnit>.self, options: .all)
	#expect(atomic.hasValue && atomic.hasChildren && atomic.isAtomic && atomic.propertyOverlay == nil)
	let scalar = SBJStructuralType.valueCapabilities(of: String.self, options: .all)
	#expect(scalar.hasValue && !scalar.hasChildren)
	let owner = SBJStructuralType.valueCapabilities(of: SBJStructureSampleLiveCooking.self, options: .all)
	#expect(!owner.hasValue && owner.hasChildren)
	let array = SBJStructuralType.valueCapabilities(of: [Int].self, options: .all)
	#expect(!array.hasValue && array.hasChildren)
	let optional = SBJStructuralType.valueCapabilities(of: SBJStructureSampleOvenTemperature?.self, options: .all)
	#expect(optional.hasValue && optional.hasChildren)
	let explicitlyExpanded = SBJStructuralType.valueCapabilities(of: SBJStructureSampleOvenTemperature.self, atomicOverride: false, options: .all)
	#expect(explicitlyExpanded.hasValue && explicitlyExpanded.hasChildren && explicitlyExpanded.propertyOverlay != nil)
	let declaration = try #require(SBJStructuralTraversal.definition(of: SBJStructureSampleLiveCooking.self, options: .all).first)
	let occurrence = try #require(SBJStructuralTraversal.descendants(in: cooking, options: .all).first { $0.identityPath == ["property:ovenTemperature"] })
	#expect(declaration.valueCapabilities(options: .all).hasValue)
	#expect(occurrence.valueCapabilities(options: .all).hasChildren)
}


@Test func ovenEditorExclusionIsConsumerSelected() throws {
	let oven = SBJStructureSampleLiveCooking().ovenTemperature
	let type = SBJStructureSampleOvenTemperature.self
	let target = try #require(type.propertyMetadata(for: \.targetTemperature))
	#expect(!target.isPresentationExcluded)
	#expect(SBJUsagePolicy.isConsumerPresentationExcluded(target.hints, from: .editor))
	#expect(SBJTraversalOptions.all.includes(target))
	#expect(SBJTraversalOptions.definition.includes(target))
	#expect(!SBJTraversalOptions.all.union(.editorPresentation).includes(target))
	let all = SBJStructuralTraversal.descendants(in: oven, options: .all).map(\.identityPath)
	let editor = SBJStructuralTraversal.descendants(in: oven, options: [.all, .editorPresentation]).map(\.identityPath)
	#expect(all.contains(["property:targetTemperature"]))
	#expect(all.contains(["property:observedTemperature"]))
	#expect(!editor.contains(["property:targetTemperature"]))
	#expect(!editor.contains(["property:observedTemperature"]))
	#expect(editor.contains(["property:available"]))
	#expect(type.propertyOverlay.writeMetadata?.keyPath == target.keyPath)
	#expect(SBJCollectionItemIdentification.declaredName(for: oven) == oven.name)
}
