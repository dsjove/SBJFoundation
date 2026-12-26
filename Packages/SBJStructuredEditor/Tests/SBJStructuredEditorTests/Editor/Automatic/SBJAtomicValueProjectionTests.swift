import SBJUIVocabulary
import SBJStructure
import SwiftUI
import Testing
@testable import SBJStructuredEditor

#if !os(tvOS) && !os(watchOS)
@SBJStructure(atomic: true)
private struct AtomicEditorFixture: SBJTextPresentable {
	@SBJInteger(range: 0...100)
	var amount = 3
	@SBJExclude var presentedValue: String { "\(amount) points" }
}

@SBJStructure
private struct AtomicOverrideEditorFixture {
	@SBJFieldPresentation(atomic: false) var expanded = AtomicEditorFixture()
	@SBJFieldPresentation(atomic: true) var collapsed = AtomicOverrideCompoundFixture()
}

@SBJStructure
private struct AtomicOverrideCompoundFixture {
	var amount = 3
}

@MainActor
@Suite struct SBJAtomicValueProjectionTests {
	@Test func atomicRowsRetainDeferredComponents() {
		let value = AtomicEditorFixture()
		let node = SBJEditorValueTraversal.node(named: "Amount", value: value, context: .root)
		#expect(node.isDisclosure)
		#expect(node.children().count == 1)
		let bound = SBJEditorValueTraversal.boundNode(named: "Amount", binding: .constant(value), context: .root, registry: .init())
		#expect(bound.isDisclosure && bound.hasValue && bound.hasChildren)
		#expect(bound.context.branch.componentDisclosure)
		#expect(bound.children().count == 1)
		// Projection tests must not read or write the application's persisted disclosure state.
		let presentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		#expect(sbjEditorRows(roots: [bound], presentationModel: presentation).map(\.id) == [bound.id])
		presentation.setUserExpansion(true, for: bound.id, search: false)
		#expect(sbjEditorRows(roots: [bound], presentationModel: presentation).map(\.id) == [bound.id] + bound.children().map(\.id))

		// Another editor session starts closed even while this session is open.
		let independentSession = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
		#expect(sbjEditorRows(roots: [bound], presentationModel: independentSession).map(\.id) == [bound.id])
		presentation.setUserExpansion(false, for: bound.id, search: false)
		#expect(sbjEditorRows(roots: [bound], presentationModel: presentation).map(\.id) == [bound.id])
		#expect(bound.renderedRow() != nil)
	}

	@Test func optionalAtomicValuesKeepDeclaredChildCapability() {
		let absent: AtomicEditorFixture? = nil
		let present: AtomicEditorFixture? = .init()
		for value in [absent, present] {
			let node = SBJEditorValueTraversal.boundNode(named: "Optional", binding: .constant(value), context: .root, registry: .init())
			#expect(node.isDisclosure)
			#expect(node.children().count == (value == nil ? 0 : 1))
		}
		#expect(!SBJEditorValueTraversal.isLeaf([AtomicEditorFixture].self))
	}

	@Test func propertyOverridesControlDisclosure() {
		let fields = SBJStructuralFieldProjection.fields(of: AtomicOverrideEditorFixture.self)
		#expect(fields.first { $0.metadata.sourceName == "expanded" }?.isTraversalDisclosure == true)
		#expect(fields.first { $0.metadata.sourceName == "collapsed" }?.isTraversalDisclosure == true)
		let expanded = fields.first { $0.metadata.sourceName == "expanded" }?.traversalNode(root: .init(), context: .root)
		#expect(expanded?.children().count == 1)
	}

	@Test func canonicalMemberEditorsRemainAvailable() {
		let value = AtomicEditorFixture()
		let children = AtomicEditorFixture._sbjStructuralBoundNodes(
			binding: SBJAnyBinding(Binding.constant(value)), originalValue: nil,
			registry: .init(), context: .root)
		#expect(children.count == 1)
		#expect(children.first?.renderedRow() != nil)
		let fields = SBJStructuralTraversal.definition(of: AtomicEditorFixture.self)
		#expect(fields.first(where: { $0.sourceName == "amount" })?.constraints.isEmpty == false)
	}
}
#endif
