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
		#expect(row.context.branch.componentDisclosure)
		let children = row.children()
		#expect(children.count == SBJStructureSampleOvenTemperature.sbjProperties.count)
		let presentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		#expect(sbjEditorRows(roots: rows, presentationModel: presentation).count == 1)
		#expect(row.renderedRow() != nil)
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
		guard case .value(let expandedValue)? = SBJEditorProjectedProperty.observation(oven, override: false) else {
			Issue.record("Atomicity override must not disable overlay access")
			return
		}
		#expect(expandedValue as? Double == 160)
		let expanded = SBJEditorValueTraversal.boundNode(named: "Oven", binding: .constant(oven),
			context: root.withBranch(branch.withAtomicityOverride(false)), registry: .init())
		#expect(expanded.isDisclosure)
		#expect(expanded.children().count == SBJStructureSampleOvenTemperature.sbjProperties.count)
	}

	@Test func typedEditorCommandsUsePrecheckAndKeepFeedbackIndependent() throws {
		let oven = SBJStructureSampleLiveCooking().ovenTemperature
		let revision = SBJStructuralDocumentRevision(documentID: "cooking", revision: 1)
		let access = SBJEditorLiveAccess(revision: { revision })
		let write = try #require(SBJStructureSampleOvenTemperature.propertyOverlay.writeKeyPath)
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
		let set = try #require(oven.sbjEditorProspectiveSetter(
			\SBJStructureSampleOvenTemperature.targetTemperature, valueType: Double.self, access: access))
		revision.value = .init(documentID: "cooking", revision: 2)
		#expect(throws: SBJStructuralTransactionError.self) { try set(210) }
		#expect(oven.requestCount == 0)
	}
}
#endif
