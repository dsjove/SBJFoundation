#if DEBUG && !os(tvOS) && !os(watchOS)
import SBJStructure
import SwiftUI
import Testing
@testable import SBJStructuredEditor

@MainActor
@Suite struct SBJEditorLiveProjectionTests {
	@MainActor
	private final class RevisionState {
		var value: SBJStructuralDocumentRevision

		init(_ value: SBJStructuralDocumentRevision) {
			self.value = value
		}
	}

	@Test func immutableGraphLinkProjectsValueAndDeferredComponents() throws {
		let cooking = SBJStructureSampleLiveCooking()
		let revision = SBJStructuralDocumentRevision(documentID: "cooking", revision: 1)
		var branch = SBJEditorBranchContext(traversalOptions: .all)
		branch.liveAccess = SBJEditorLiveAccess(revision: { revision })
		let root = SBJEditTraversalContext.root.withBranch(branch)
		let rows = SBJEditorValueTraversal.rootNodes(binding: .constant(cooking),
			originalValue: nil, registry: .init(), context: root)
		#expect(rows.count == 1)
		let row = try #require(rows.first)
		#expect(row.isDisclosure && row.hasValue && row.hasChildren)
		#expect(row.hasEditorControl)
		#expect(row.context.branch.componentDisclosure)
		let children = row.children()
		let visibleProperties = SBJStructureSampleOvenTemperature.sbjProperties.filter { branch.traversalOptions.includes($0) }
		#expect(children.count == visibleProperties.count)
		let presentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		let collapsed = sbjEditorRows(roots: rows, presentationModel: presentation)
		#expect(collapsed.count == 1)
		#expect(collapsed.first?.isDisclosure == true)
		#expect(collapsed.first?.isNavigationOnly == false)
		#expect(row.renderedRow() != nil)

		let readOnlyName = try #require(SBJStructureSampleOvenTemperature.propertyMetadata(
			for: \SBJStructureSampleOvenTemperature.requestCount)).primaryName
		let targetName = try #require(SBJStructureSampleOvenTemperature.propertyMetadata(
			for: \SBJStructureSampleOvenTemperature.targetTemperature)).primaryName
		presentation.open(row.id)
		let expandedRows = sbjEditorRows(roots: rows, presentationModel: presentation)
		#expect(!expandedRows.contains { $0.name == targetName })
		let availableName = try #require(SBJStructureSampleOvenTemperature.propertyMetadata(
			for: \.available)).primaryName
		#expect(expandedRows.contains { $0.name == availableName && $0.hasEditorControl })
		#expect(!expandedRows.contains { $0.name == readOnlyName })
		#expect(expandedRows.allSatisfy { $0.hasEditorControl || $0.isNavigationOnly })
		#expect(cooking.ovenTemperature.requestCount == 0)

		let oven = cooking.ovenTemperature
		guard case .unavailable? = SBJEditorProjectedProperty.observation(oven, override: nil) else {
			Issue.record("Expected unavailable feedback")
			return
		}
		oven.observedTemperature = 160
		guard case .value(let value)? = SBJEditorProjectedProperty.observation(oven, override: nil) else {
			Issue.record("Expected observed temperature")
			return
		}
		#expect(value as? Double == 160)
		#expect(SBJEditorProjectedProperty.feedbackText(.unavailable) == nil)
		#expect(SBJEditorProjectedProperty.feedbackText(.value(value)) != nil)
		guard case .value(let expandedValue)? = SBJEditorProjectedProperty.observation(oven, override: false) else {
			Issue.record("Atomicity override must not disable overlay access")
			return
		}
		#expect(expandedValue as? Double == 160)
		let expanded = SBJEditorValueTraversal.boundNode(named: "Oven", binding: .constant(oven),
			context: root.withBranch(branch.withAtomicityOverride(false)), registry: .init())
		#expect(expanded.isDisclosure)
		#expect(expanded.children().count == visibleProperties.count)
	}

	@Test func liveNavigationRequiresPopulatedWritableDescendants() throws {
		let cooking = SBJStructureSampleLiveCooking()
		let revision = SBJStructuralDocumentRevision(documentID: "cooking", revision: 1)
		var branch = SBJEditorBranchContext(traversalOptions: .all)
		branch.liveAccess = SBJEditorLiveAccess(revision: { revision })
		let root = SBJEditTraversalContext.root.withBranch(branch)
		let registry = SBJEditorRegistry()
		cooking.ovenTemperature.available = false
		// Eligibility is not admission: unavailable equipment still exposes its
		// controls, and validation occurs only when a value is assigned.
		let empty = SBJEditorValueTraversal.boundNode(
			named: "Empty", binding: .constant([SBJStructureSampleOvenTemperature]()),
			context: root.property("empty"), registry: registry)
		let absent = SBJEditorValueTraversal.boundNode(
			named: "Absent", binding: .constant(Optional<SBJStructureSampleOvenTemperature>.none),
			context: root.property("absent"), registry: registry)
		let populated = SBJEditorValueTraversal.boundNode(
			named: "Equipment", binding: .constant([cooking.ovenTemperature]),
			context: root.property("equipment"), registry: registry)
		let presentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		let rows = [empty, absent, populated]
		#expect(empty.hasChildren && absent.hasChildren)
		let visible = sbjEditorRows(roots: rows, presentationModel: presentation)
		#expect(visible.map(\.id) == [populated.id])
		#expect(visible.first?.isNavigationOnly == true)
		#expect(visible.first?.isDisclosure == true)
		#expect(visible.first?.context.branch.componentDisclosure == false)
		presentation.open(populated.id)
		let expanded = sbjEditorRows(roots: rows, presentationModel: presentation)
		#expect(expanded.count == 2)
		#expect(expanded.last?.hasEditorControl == true)
		#expect(expanded.last?.name == cooking.ovenTemperature.name)
		#expect(expanded.last?.title == cooking.ovenTemperature.name)
		#expect(cooking.ovenTemperature.requestCount == 0)

		presentation.searchCriteria.searchQuery = "No matching equipment"
		#expect(sbjEditorRows(roots: rows, presentationModel: presentation).isEmpty)
	}

	@Test func sharedProjectionAndAssignmentStrategies() throws {
		let direct = SBJStructureSampleLiveCooking()
		let live = SBJStructureSampleLiveCooking()
		let revision = SBJStructuralDocumentRevision(documentID: "cooking", revision: 1)
		var prospective = SBJEditorBranchContext(traversalOptions: .all)
		prospective.liveAccess = SBJEditorLiveAccess(revision: { revision })
		let directContext = SBJEditTraversalContext.root.withBranch(.init(traversalOptions: .all))
		let liveContext = SBJEditTraversalContext.root.withBranch(prospective)
		var registry = SBJEditorRegistry()
		registry.registerValueTransform(\SBJStructureSampleOvenTemperature.targetTemperature) { $0 + 5 }

		let directRows = SBJEditorValueTraversal.rootNodes(binding: .constant(direct),
			originalValue: nil, registry: registry, context: directContext)
		let liveRows = SBJEditorValueTraversal.rootNodes(binding: .constant(live),
			originalValue: nil, registry: registry, context: liveContext)
		let directPresentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		let livePresentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		let directOverlay = try #require(directRows.first)
		let liveOverlay = try #require(liveRows.first)
		#expect(directOverlay.hasEditorControl && liveOverlay.hasEditorControl)
		directPresentation.open(directOverlay.id)
		livePresentation.open(liveOverlay.id)
		let directVisible = sbjEditorRows(roots: directRows, presentationModel: directPresentation)
		let liveVisible = sbjEditorRows(roots: liveRows, presentationModel: livePresentation)
		#expect(directVisible.map(\.id) == liveVisible.map(\.id))
		#expect(directVisible.map(\.isDisclosure) == liveVisible.map(\.isDisclosure))
		#expect(directVisible.map(\.hasEditorControl) == liveVisible.map(\.hasEditorControl))
		#expect(direct.ovenTemperature.requestCount == 0 && live.ovenTemperature.requestCount == 0)

		let directAssignment = SBJEditorAssignment<Double>.property(
			root: .constant(direct.ovenTemperature), keyPath: \SBJStructureSampleOvenTemperature.targetTemperature,
			registry: registry, context: directContext)
		let liveAssignment = SBJEditorAssignment<Double>.property(
			root: .constant(live.ovenTemperature), keyPath: \SBJStructureSampleOvenTemperature.targetTemperature,
			registry: registry, context: liveContext)
		let directSet = try #require(directAssignment.assign)
		let liveSet = try #require(liveAssignment.assign)
		try directSet(195)
		try liveSet(195)
		#expect(direct.ovenTemperature.targetTemperature == 200)
		#expect(live.ovenTemperature.targetTemperature == 200)
		#expect(direct.ovenTemperature.observedTemperature == nil && live.ovenTemperature.observedTemperature == nil)
		#expect(throws: SBJValidationError.self) { try liveSet(249) }
		#expect(live.ovenTemperature.targetTemperature == 200)
		#expect(live.ovenTemperature.requestCount == 1)
		var failure: String? = nil
		let binding = liveAssignment.binding(onFailure: { failure = $0 })
		binding.wrappedValue = 249
		#expect(failure != nil)
		#expect(binding.wrappedValue == 200)
		binding.wrappedValue = 175
		#expect(failure == nil)
		#expect(binding.wrappedValue == 180)
		#expect(live.ovenTemperature.requestCount == 2)
	}

	@Test func emptyCollectionEditingIsAnOperationNotADisclosure() throws {
		let directContext = SBJEditTraversalContext.root.withBranch(.init(traversalOptions: .all))
		let node = SBJEditorValueTraversal.boundNode(named: "Equipment",
			binding: .constant([SBJStructureSampleOvenTemperature]()), context: directContext, registry: .init())
		let rows = sbjEditorRows(roots: [node], presentationModel: .init(expansionOptions: .sessionOnly))
		let row = try #require(rows.first)
		#expect(row.hasEditorControl)
		#expect(!row.isDisclosure)
		#expect(row.endDividerLevels.isEmpty)
	}

	@Test func typedEditorCommandsUsePrecheckAndKeepFeedbackIndependent() throws {
		let oven = SBJStructureSampleLiveCooking().ovenTemperature
		let revision = SBJStructuralDocumentRevision(documentID: "cooking", revision: 1)
		let access = SBJEditorLiveAccess(revision: { revision })
		let write = try #require(SBJStructureSampleOvenTemperature.propertyOverlay.writeKeyPath)
		if let _ = oven.sbjEditorProspectiveSetter(
			\SBJStructureSampleOvenTemperature.requestCount, valueType: Int.self, access: access) {
			Issue.record("An immutable property unexpectedly has an assignment")
		}
		let set = try #require(oven.sbjEditorProspectiveSetter(write, valueType: Double.self, access: access))
		if let _ = oven.sbjEditorProspectiveSetter(write, valueType: Int.self, access: access) {
			Issue.record("Wrong operand type unexpectedly accepted")
		}

		#expect(throws: SBJValidationError.self) { try set(300) }
		#expect(oven.requestCount == 0)
		oven.available = false
		#expect(throws: SBJValidationError.self) { try set(200) }
		#expect(oven.requestCount == 0)
		oven.available = true

		try set(200)
		#expect(oven.requestCount == 1)
		#expect(oven.targetTemperature == 200)
		#expect(oven.observedTemperature == nil)
	}

	@Test func obsoleteEditorCommandDoesNotAssign() throws {
		let oven = SBJStructureSampleLiveCooking().ovenTemperature
		let revision = RevisionState(.init(documentID: "cooking", revision: 1))
		let access = SBJEditorLiveAccess(revision: { revision.value })
		var branch = SBJEditorBranchContext(traversalOptions: .all)
		branch.liveAccess = access
		let assignment = SBJEditorAssignment<Double>.property(root: .constant(oven),
			keyPath: \SBJStructureSampleOvenTemperature.targetTemperature,
			registry: .init(), context: .root.withBranch(branch))
		let set = try #require(assignment.assign)
		revision.value = .init(documentID: "cooking", revision: 2)
		#expect(throws: SBJStructuralTransactionError.self) { try set(210) }
		#expect(oven.requestCount == 0)
	}

	@Test func textDraftUsesOneAssignmentPerSubmission() throws {
		let oven = SBJStructureSampleLiveCooking().ovenTemperature
		let revision = SBJStructuralDocumentRevision(documentID: "cooking", revision: 1)
		var branch = SBJEditorBranchContext(traversalOptions: .all)
		branch.liveAccess = SBJEditorLiveAccess(revision: { revision })
		let assignment = SBJEditorAssignment<Double>.property(root: .constant(oven),
			keyPath: \SBJStructureSampleOvenTemperature.targetTemperature,
			registry: .init(), context: .root.withBranch(branch))
		var failure: String? = nil
		let binding = assignment.binding(onFailure: { failure = $0 })
		var draft = SBJEditorTextDraft(formatted: String(binding.wrappedValue))
		let initialProposal = draft.takeProposal(parse: { Double($0) })
		#expect(initialProposal == nil)
		draft.edit("1")
		draft.edit("10")
		draft.edit("100")
		oven.observedTemperature = 160
		draft.synchronize("180")
		#expect(draft.text == "100")
		#expect(oven.requestCount == 0)
		let firstProposal = draft.takeProposal(parse: { Double($0) })
		binding.wrappedValue = try #require(firstProposal)
		#expect(oven.requestCount == 1)
		#expect(oven.targetTemperature == 100)
		#expect(oven.observedTemperature == 160)
		let duplicateProposal = draft.takeProposal(parse: { Double($0) })
		#expect(duplicateProposal == nil)
		#expect(failure == nil)
		// An invalid parse stays local, and a valid but inadmissible proposal
		// is rejected at the existing binding boundary.
		draft.edit("-")
		let invalidProposal = draft.takeProposal(parse: { Double($0) })
		#expect(invalidProposal == nil)
		#expect(draft.isPending)
		draft.edit("300")
		let rejectedProposal = draft.takeProposal(parse: { Double($0) })
		binding.wrappedValue = try #require(rejectedProposal)
		#expect(oven.requestCount == 1)
		#expect(oven.targetTemperature == 100)
		#expect(SBJEditorRowStatus().includingAssignmentFailure(failure).isInvalid)
		let duplicateRejectedProposal = draft.takeProposal(parse: { Double($0) })
		#expect(duplicateRejectedProposal == nil)
		draft.edit("200")
		let finalProposal = draft.takeProposal(parse: { Double($0) })
		binding.wrappedValue = try #require(finalProposal)
		#expect(oven.requestCount == 2)
		#expect(!SBJEditorRowStatus().includingAssignmentFailure(failure).isInvalid)
		#expect(SBJEditorRowStatus(isInvalid: true).includingAssignmentFailure(nil).isInvalid)
	}

}
#endif
