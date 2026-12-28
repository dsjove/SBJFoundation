import SBJUIVocabulary
#if DEBUG && !os(tvOS) && !os(watchOS)
import SwiftUI
import Testing
import SBJStructure
@testable import SBJStructuredEditor

@MainActor
struct SBJEditorReadOnlyFilterTests {
	@Test func defaultsToWritableFieldsAndPreservesSemanticDefinition() {
		#expect(!SBJTraversalOptions.editor.contains(.readOnly))
		#expect(SBJTraversalOptions.all.contains(.readOnly))
		let writable = SBJStructuralFieldProjection.fields(of: SBJStructureSampleReadOnlyChild.self)
		let all = SBJStructuralFieldProjection.fields(of: SBJStructureSampleReadOnlyChild.self, traversalOptions: .all)
		#expect(writable.map { $0.metadata.sourceName } == ["value", "editableComputed"])
		#expect(all.map { $0.metadata.sourceName } == ["value", "identifier", "derived", "editableComputed"])
		#expect(all.filter { $0.metadata.access == .readOnly }.count == 2)
		#expect(SBJStructureSampleReadOnlyChild.sbjProperties.filter { !$0.isPresentationExcluded }.map(\.sourceName) == all.map { $0.metadata.sourceName })
		#expect(SBJStructureSampleReadOnlyChild.sbjProperties.contains { $0.sourceName == "excluded" })
		#expect(SBJStructureSampleReadOnlyChild._sbjStructuralFieldCount() == 2)
		#expect(SBJStructureSampleReadOnlyChild._sbjStructuralFieldCount(traversalOptions: .all) == 4)
	}

	@Test func filterAppliesToBoundAndUnboundNestedTraversal() throws {
		let root = SBJStructureSampleReadOnlyRoot()
		for showsReadOnly in [false, true] {
			let context = SBJEditTraversalContext.root.withBranch(.init(traversalOptions: showsReadOnly ? .all : .editor))
			let snapshot = SBJStructureSampleReadOnlyRoot._sbjStructuralTraversalNodes(value: root, context: context)
			let bound = SBJStructureSampleReadOnlyRoot._sbjStructuralBoundNodes(
				binding: SBJAnyBinding(Binding.constant(root)), originalValue: root,
				registry: .init(), context: context
			)
			let expected = showsReadOnly ? ["Value", "Identifier", "Derived", "Editable Computed"] : ["Value", "Editable Computed"]
			for nodes in [snapshot, bound] {
				for name in ["Child", "Optional Child"] {
					let node = try #require(nodes.first { $0.name == name })
					#expect(node.children().map(\.name) == expected)
				}
				for name in ["Children", "Named Children", "Choice"] {
					let node = try #require(nodes.first { $0.name == name })
					let item = try #require(node.children().first)
					#expect(item.children().map(\.name) == expected)
					#expect(item.context.branch.traversalOptions == (showsReadOnly ? SBJTraversalOptions.all.union(.editorPresentation) : .editor))
				}
			}
		}
	}

	@Test func togglingDoesNotChangeWritableIdentityOrLocation() {
		let root = SBJStructureSampleReadOnlyChild()
		let hidden = SBJStructureSampleReadOnlyChild._sbjStructuralTraversalNodes(value: root, context: .root)
		let shown = SBJStructureSampleReadOnlyChild._sbjStructuralTraversalNodes(
			value: root, context: .root.withBranch(.init(traversalOptions: .all))
		)
		for row in hidden {
			let matching = shown.first { $0.name == row.name }
			#expect(matching?.id == row.id)
			#expect(matching?.context.indexPath == row.context.indexPath)
		}
	}

	@Test func textSearchDoesNotRevealHiddenPropertiesOrTheirAncestors() {
		let root = SBJStructureSampleReadOnlyRoot()
		let presentation = SBJEditorPresentationModel(searchCriteria: .init(searchQuery: "derived-token"), expansionOptions: .sessionOnly)
		for showsReadOnly in [false, true] {
			let context = SBJEditTraversalContext.root.withBranch(.init(traversalOptions: showsReadOnly ? .all : .editor))
			let bound = SBJStructureSampleReadOnlyRoot._sbjStructuralBoundNodes(
				binding: SBJAnyBinding(Binding.constant(root)), originalValue: root,
				registry: .init(), context: context
			)
			let rows = sbjEditorRows(roots: bound, presentationModel: presentation)
			// Discovery may include read-only declarations, but the editor
			// never presents them as editable rows or search results.
			#expect(rows.isEmpty)
		}
	}
}
#endif
