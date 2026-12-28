import SBJStructure
import SBJLocalization
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// One logical field in the traversal, independent of the SwiftUI view used
/// to display that field. Children are deferred until requested;
/// presentation may inspect descriptors to determine reachable writes.
@MainActor
struct SBJEditorTraversalNode: Identifiable {
	var context: SBJEditTraversalContext
	let name: String
	/// The name suitable for navigation/search, independent of visual label.
	let title: String
	/// Declared potential children are narrowed to actual visible children
	/// during row projection.
	var isDisclosure: Bool
	let hasEditorControl: Bool
	private let navigationInfo: SBJNomenclature?
	var isNavigationOnly: Bool = false
	/// Nil only for synthetic editor rows without a canonical structural type.
	let valueCapabilities: SBJStructuralValueCapabilities?
	var hasValue: Bool { valueCapabilities?.hasValue ?? false }
	var hasChildren: Bool { valueCapabilities?.hasChildren ?? isDisclosure }
	private let descend: (SBJEditTraversalContext) -> [SBJEditorTraversalNode]
	private let renderRow: ((SBJEditTraversalContext) -> AnyView)?
	/// Footer decorations assigned by ancestor groups, deepest first.
	/// A divider is part of the final visible row, not a separate hierarchy node.
	var endDividerLevels: [Int] = []
	private let includeRow: (SBJStructuralSearchCriteria) -> Bool

	nonisolated var id: SBJEditorItemIdentifier { context.itemIdentifier }
	var depth: Int { context.treeLevel }
	var disclosureMode: SBJPresentationDisclosureMode { context.branch.disclosureMode }

	init(
		context: SBJEditTraversalContext,
		name: String,
		title: String? = nil,
		disclosureMode: SBJPresentationDisclosureMode? = nil,
		isDisclosure: Bool = false,
		valueCapabilities: SBJStructuralValueCapabilities? = nil,
		hasEditorControl: Bool = true,
		navigationInfo: SBJNomenclature? = nil,
		render: ((SBJEditTraversalContext) -> AnyView)? = nil,
		isIncluded: @escaping (SBJStructuralSearchCriteria) -> Bool = { _ in true },
		children: @escaping (SBJEditTraversalContext) -> [SBJEditorTraversalNode] = { _ in [] }
	) {
		self.context = context.withBranch(context.branch.withDisclosureMode(disclosureMode ?? context.branch.disclosureMode))
		self.name = name
		self.title = title ?? name
		self.isDisclosure = isDisclosure
		self.hasEditorControl = hasEditorControl
		self.navigationInfo = navigationInfo
		self.valueCapabilities = valueCapabilities
		self.descend = children
		self.renderRow = render
		self.includeRow = isIncluded
	}

	func children() -> [SBJEditorTraversalNode] { descend(context) }

	func renderedRow() -> AnyView? {
		if isNavigationOnly {
			return AnyView(SBJEditorNomenclatureContainer(
				content: AnyView(SBJEditorNavigationHeader(label: name, context: context)),
				propertyName: name, info: navigationInfo, branch: context.branch
			))
		}
		return renderRow?(context)
	}

	func isIncluded(in criteria: SBJStructuralSearchCriteria) -> Bool { includeRow(criteria) }


}

/// Projects the currently exposed hierarchy without constructing descendant views.
/// Disclosure preferences remain separate from transient search/navigation expansion.
@MainActor
func sbjEditorRows(
	roots: [SBJEditorTraversalNode],
	presentationModel: SBJEditorPresentationModel,
	temporarilyExpanded: (SBJEditorTraversalNode) -> Bool = { _ in false }
) -> [SBJEditorTraversalNode] {
	// Use Structure's walker for reachability, stopping at the first admitted
	// assignment. This visits descriptors, never controls or prechecks.
	func reachesEditorControl(_ child: SBJEditorTraversalNode) -> Bool {
		let result = SBJStructuralTraversal.traverse(from: child, order: .ownershipFirst, maximumNodes: Int.max) { node in
			if node.hasEditorControl { return .stop }
			return .children(node.hasChildren ? node.children() : [], complete: true)
		}
		return result.termination == .visitorStopped
	}

	// Filtering is a property of the complete model subtree, not merely of
	// currently exposed rows. In particular, a changed descendant must not be
	// discarded because its parent does not independently match the filter.
	func project(
		_ candidate: SBJEditorTraversalNode,
		criteria: SBJStructuralSearchCriteria,
		expectedLevel: Int
	) -> [SBJEditorTraversalNode] {
		var node = candidate
		node.context = node.context.atTreeLevel(expectedLevel)
		let navigationMatch = presentationModel.navigationTarget?.contains(node.context.navigationPath) == true
		let directlyIncluded = node.hasEditorControl && (navigationMatch || node.isIncluded(in: criteria))
		let searchExpansion = criteria.forcesExpansion(hasContent: nil)
		let navigationExpansion = navigationMatch
		let isExpanded = presentationModel.resolved(
			node.id,
			mode: node.disclosureMode,
			search: searchExpansion || temporarilyExpanded(node),
			navigation: navigationExpansion
		)

		var descendants: [SBJEditorTraversalNode] = []
		var hadChildren = false
		if isExpanded {
			let childCriteria = criteria.descendingPastMatchedLabel(node.title)
			let children = node.children()
			hadChildren = !children.isEmpty
			for child in children {
				descendants.append(contentsOf: project(
					child, criteria: childCriteria,
					expectedLevel: node.context.treeLevel + 1
				))
			}
		} else if node.hasChildren {
			hadChildren = node.children().contains(where: reachesEditorControl)
		}

		// One inclusion rule: own operation or reachable operation. A
		// declaration with no populated/editable children is not a disclosure.
		node.isDisclosure = isExpanded ? !descendants.isEmpty : hadChildren
		node.isNavigationOnly = !directlyIncluded
		guard directlyIncluded || node.isDisclosure else { return [] }
		var branch = node.context.branch
		branch.componentDisclosure = !node.isNavigationOnly && branch.componentDisclosure && node.isDisclosure
		if !node.isDisclosure { branch.disclosureMode = .alwaysOpen }
		node.context = node.context.withBranch(branch)

		node.context = node.context.withBranch(node.context.branch.withSearchCriteria(criteria))
		var result = [node]
		result.append(contentsOf: descendants)
		if isExpanded && node.isDisclosure {
			result[result.count - 1].endDividerLevels.append(node.context.treeLevel + 1)
		}
		return result
	}

	var criteria = presentationModel.searchCriteria
	if roots.first?.context.branch.liveAccess != nil { criteria.showChangedOnly = false }
	return roots.flatMap { root in
		project(root, criteria: criteria,
				expectedLevel: root.context.treeLevel)
	}
}

#endif
