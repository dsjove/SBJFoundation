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
	#expect(overlay.writeAssignment == .referenceWritable)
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

@Test func immutableReferenceDoesNotMakeItsPropertiesImmutable() throws {
	let model = SBJStructureSampleReferenceAccess()
	let fields = SBJStructuralTraversal.descendants(in: model, options: .all)
	let reference = try #require(fields.first { $0.identityPath == ["property:reference"] })
	let list = try #require(fields.first { $0.identityPath == ["property:references"] })
	let fixed = try #require(fields.first { $0.identityPath == ["property:fixed", "property:rank"] })
	#expect(!reference.isWritableProperty && !list.isWritableProperty && !fixed.isWritableProperty)
	let metadata = try #require(SBJStructureSampleReferenceIngredient.propertyMetadata(for: \.quantity))
	#expect(metadata.assignment == .referenceWritable)
	let rank = try #require(SBJStructureSampleEdgeItem.propertyMetadata(for: \.rank))
	#expect(rank.assignment == .valueWritable)
	let slot = try #require(SBJStructureSampleReferenceAccess.propertyMetadata(for: \.reference))
	#expect(slot.assignment == .readOnly)
	for path in [
		["property:reference", "property:quantity"],
		["property:optionalReference", "property:quantity"],
		["property:references", "item:slot:0", "property:quantity"],
		["property:mapping", "key:\"reserve\"", "property:quantity"]
	] {
		let field = try #require(fields.first { $0.identityPath == path })
		#expect(field.isWritableProperty)
		let updated = try SBJStructuralMutation.replacing(model, at: field.locationPath[...], with: 8)
		#expect(updated.reference === model.reference)
		let actual = try #require(SBJStructuralTraversal.descendants(in: updated).first { $0.identityPath == path })
		#expect(actual.value as? Int == 8)
	}
	#expect(model.reference.quantity == 8)
	#expect(model.optionalReference?.quantity == 8)
	#expect(model.mapping["reserve"]?.quantity == 8)
	#expect(throws: SBJStructuralMutationError.immutableProperty) {
		try SBJStructuralMutation.replacing(model, at: fixed.locationPath[...], with: 12)
	}
	#expect(throws: SBJStructuralMutationError.immutableProperty) {
		try SBJStructuralMutation.replacing(model, at: reference.locationPath[...], with: SBJStructureSampleReferenceIngredient())
	}
	#expect(model.fixed.rank == 3)
	let nested = try #require(fields.first { $0.identityPath == ["property:replaceableReference", "property:quantity"] })
	let changed = try SBJStructuralMutation.replacing(model, at: nested.locationPath[...], with: 10)
	#expect(changed.replaceableReference.quantity == 10)
	#expect(changed.replacementCount == 0)
	let replaceable = try #require(fields.first { $0.identityPath == ["property:replaceableReference"] })
	let replacement = SBJStructureSampleReferenceIngredient(quantity: 12)
	let replaced = try SBJStructuralMutation.replacing(model, at: replaceable.locationPath[...], with: replacement)
	#expect(replaced.replaceableReference === replacement)
	#expect(replaced.replacementCount == 1)
	#expect(model.replaceableReference !== replacement)
}

@Test func referenceSetterDoesNotRequireReplacingAnImmutableOwner() throws {
	let cooking = SBJStructureSampleLiveCooking()
	let oven = cooking.ovenTemperature
	let fields = SBJStructuralTraversal.descendants(in: cooking, options: .all)
	let target = try #require(fields.first { $0.identityPath == ["property:ovenTemperature", "property:targetTemperature"] })
	let count = try #require(fields.first { $0.identityPath == ["property:ovenTemperature", "property:requestCount"] })
	#expect(target.isWritableProperty && !count.isWritableProperty)
	// This is the low-level local mutation operation; transaction validation and
	// isolation remain the caller's responsibility.
	let result = try SBJStructuralMutation.replacing(cooking, at: target.locationPath[...], with: 220.0)
	#expect(result === cooking)
	#expect(result.ovenTemperature === oven)
	#expect(oven.targetTemperature == 220 && oven.requestCount == 1)
}
