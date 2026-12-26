import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI

enum SBJEditorRootValidationResult {
	case uncomputed
	case computed(SBJValidationError?)

	func resolving<Root>(_ root: Root) -> SBJValidationError? {
		switch self {
		case .uncomputed:
			return SBJInvariantCheck.validationError(
				root,
				at: SBJValidationKeyPath(\Root.self)
			)
		case .computed(let error):
			return error
		}
	}
}

/// Type-erased property descriptor used by the generated SwiftUI editor.
///
/// The descriptor consumes canonical metadata and owns automatic-editor concerns such
/// as search/filtering, validation state, and type erasure; actual field rendering
/// is delegated to `SBJEditField`.
@MainActor
public struct SBJEditorPropertyDescriptor<Root: SBJMutableStructure> {
	public let name: String
	let traversalDisclosureMode: SBJPresentationDisclosureMode
	let isTraversalDisclosure: Bool
	public let metadata: SBJPropertyMetadata<Root>
	private let makeView:
		(
			Binding<Root>, Root?, SBJEditorRegistry, String?, SBJEditorFocusRequest?, Bool,
			SBJEditTraversalContext, Bool
		) -> AnyView
	private let collectIssues: (Root, [String], SBJEditorRegistry, SBJTraversalOptions) -> [SBJEditorCapabilityIssue]
	private let traverseChildren: (Root, SBJEditTraversalContext) -> [SBJEditorTraversalNode]
	private let traverseBoundChildren: (Binding<Root>, Root?, SBJEditorRegistry, SBJEditTraversalContext) -> [SBJEditorTraversalNode]

	init<Value>(
		metadata: SBJPropertyMetadata<Root>,
		keyPath: WritableKeyPath<Root, Value>,
		disclosureMode: SBJPresentationDisclosureMode = .closed
	) {
		let name = metadata.primaryName
		self.name = name
		self.traversalDisclosureMode = disclosureMode
		self.isTraversalDisclosure = SBJEditorValueTraversal.hasChildren(Value.self, options: .all)
		self.metadata = metadata
		let configuration = SBJEditFieldConfiguration(metadata: metadata)

		self.makeView = {
			root, originalRoot, registry, overrideName, focusRequest, labelIsUnknown, context, headerOnly in
			if context.branch.liveAccess != nil || context.branch.readOnlyInspection {
				return SBJEditorProjectedProperty.liveField(
					label: overrideName ?? name, root: root, keyPath: keyPath,
					configuration: configuration, registry: registry,
					context: context.withBranch(context.branch.withAtomicityOverride(configuration.atomicityOverride).withDisclosureMode(disclosureMode)),
					allowWrite: true
				)
			}
			return AnyView(
				SBJEditField(
					root: root,
					originalRoot: originalRoot,
					keyPath: keyPath,
					label: overrideName ?? name,
					propertyName: name,
					registry: registry,
					configuration: configuration,
					focusRequest: focusRequest,
					labelIsUnknown: labelIsUnknown,
					context: context.withBranch(context.branch.withDisclosureMode(disclosureMode)),
					headerOnly: headerOnly
				)
			)
		}
		self.traverseChildren = { root, context in
			SBJEditorValueTraversal.children(
				of: root[keyPath: keyPath],
				context: context.withBranch(context.branch.withAtomicityOverride(SBJStructuralType.atomicityOverride(in: metadata.hints))),
				itemTitleKey: configuration.collectionItemTitleKey,
				identityKeyPath: configuration.collectionIdentityKeyPath,
				elementPresentation: configuration.collectionElementPresentation
			)
		}
		self.traverseBoundChildren = { root, originalRoot, registry, context in
			let child = context.branch.liveAccess == nil && !context.branch.readOnlyInspection ? root[dynamicMember: keyPath] :
				Binding(get: { root.wrappedValue[keyPath: keyPath] }, set: { _ in })
			return SBJEditorValueTraversal.boundChildren(
				of: child,
				originalValue: originalRoot?[keyPath: keyPath],
				context: context.withBranch(context.branch.withAtomicityOverride(SBJStructuralType.atomicityOverride(in: metadata.hints))),
				registry: registry,
				itemTitleKey: configuration.collectionItemTitleKey,
				identityKeyPath: configuration.collectionIdentityKeyPath,
				elementPresentation: configuration.collectionElementPresentation,
				dictionaryPresentation: configuration.dictionaryPresentation,
				constraints: configuration.constraintProjection,
				reorderable: configuration.collectionReorderable,
				removable: configuration.collectionRemovable,
				insertable: configuration.collectionInsertable
			)
		}
		self.collectIssues = { root, path, registry, traversalOptions in
			SBJValueEditor.collectIssues(
				value: root[keyPath: keyPath],
				path: path + [name],
				registry: registry,
				traversalOptions: traversalOptions,
				collectionItemTitleKey: configuration.collectionItemTitleKey
			)
		}
	}

	/// Read-only properties use their canonical metadata and never create a writable binding.
	init<Value>(metadata: SBJPropertyMetadata<Root>, readOnly keyPath: KeyPath<Root, Value>) {
		let name = metadata.primaryName
		self.name = name
		self.metadata = metadata
		self.traversalDisclosureMode = .closed
		self.isTraversalDisclosure = SBJEditorValueTraversal.hasChildren(Value.self, options: .all)
		let configuration = SBJEditFieldConfiguration(metadata: metadata)
		self.makeView = { root, _, registry, overrideName, _, _, context, _ in
			if context.branch.liveAccess != nil || context.branch.readOnlyInspection {
				return SBJEditorProjectedProperty.liveField(
					label: overrideName ?? name, root: root, keyPath: keyPath,
					configuration: configuration, registry: registry,
					context: context.withBranch(context.branch.withAtomicityOverride(configuration.atomicityOverride)),
					allowWrite: false
				)
			}
			return AnyView(
				SBJEditorNomenclatureContainer(
					content: AnyView(SBJEditorRow(context: context) {
						HStack(alignment: .firstTextBaseline) {
							Text(overrideName ?? name)
							Spacer(minLength: 8)
							Text(SBJEditorReadOnlyValue.text(root.wrappedValue[keyPath: keyPath], hints: metadata.hints, constraints: metadata.constraints, traversalOptions: context.branch.traversalOptions))
								.foregroundStyle(.secondary)
								.textSelection(.enabled)
						}
					}), propertyName: name, info: metadata.info,
					caseInfo: { SBJEditorEnumCaseInformation.info(for: root.wrappedValue[keyPath: keyPath]) },
					branch: context.branch
				)
			)
		}
		self.traverseChildren = { root, context in
			SBJEditorValueTraversal.children(of: root[keyPath: keyPath],
				context: context.withBranch(context.branch.withAtomicityOverride(configuration.atomicityOverride)),
				itemTitleKey: configuration.collectionItemTitleKey,
				identityKeyPath: configuration.collectionIdentityKeyPath,
				elementPresentation: configuration.collectionElementPresentation)
		}
		self.traverseBoundChildren = { root, _, registry, context in
			let binding = Binding<Value>(get: { root.wrappedValue[keyPath: keyPath] }, set: { _ in })
			var branch = context.branch.withAtomicityOverride(configuration.atomicityOverride)
			if branch.liveAccess == nil { branch.readOnlyInspection = true }
			return SBJEditorValueTraversal.boundChildren(
				of: binding, context: context.withBranch(branch),
				registry: registry, itemTitleKey: configuration.collectionItemTitleKey,
				identityKeyPath: configuration.collectionIdentityKeyPath,
				elementPresentation: configuration.collectionElementPresentation,
				dictionaryPresentation: configuration.dictionaryPresentation,
				constraints: configuration.constraintProjection, reorderable: false, removable: false, insertable: false
			)
		}
		self.collectIssues = { _, _, _, _ in [] }
	}

	/// A render-independent logical traversal node. The generic property's
	/// child enumeration is deferred until the caller requests it.
	func traversalNode(root: Root, context: SBJEditTraversalContext) -> SBJEditorTraversalNode {
		SBJEditorTraversalNode(
			context: context,
			name: name,
			disclosureMode: traversalDisclosureMode,
			isDisclosure: SBJEditorValueTraversal.hasChildren(metadata.valueType, options: context.branch.traversalOptions),
			valueCapabilities: SBJStructuralType.valueCapabilities(of: metadata.valueType,
				atomicOverride: SBJStructuralType.atomicityOverride(in: metadata.hints), options: context.branch.traversalOptions),
			children: { [traverseChildren] projectedContext in
				traverseChildren(root, projectedContext)
			}
		)
	}

	/// A live row descriptor. Render closures retain the *binding*, not a
	/// snapshot of the value, so lazily created rows edit the current model.
	func boundTraversalNode(
		root: Binding<Root>,
		originalRoot: Root? = nil,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext
	) -> SBJEditorTraversalNode {
		let hasChildren = SBJEditorValueTraversal.hasChildren(metadata.valueType, options: context.branch.traversalOptions)
		var branch = context.branch
		branch.componentDisclosure = hasChildren && (
			SBJEditorValueTraversal.isLeaf(metadata.valueType, override: SBJStructuralType.atomicityOverride(in: metadata.hints)) ||
			registry.hasCustomEditor(metadata.valueType) || branch.readOnlyInspection || metadata.access == .readOnly)
		return SBJEditorTraversalNode(
			context: context.withBranch(branch),
			name: name,
			disclosureMode: traversalDisclosureMode,
			isDisclosure: hasChildren,
			valueCapabilities: SBJStructuralType.valueCapabilities(of: metadata.valueType,
				atomicOverride: SBJStructuralType.atomicityOverride(in: metadata.hints), options: branch.traversalOptions),
			render: { [self] renderedContext in
				view(root: root, originalRoot: originalRoot, registry: registry,
						 context: renderedContext,
						 applyFiltering: false, headerOnly: true)
			},
			isIncluded: { [self] criteria in
				if context.branch.liveAccess != nil, criteria.showChangedOnly { return false }
				return self.isIncluded(root: root.wrappedValue, originalRoot: originalRoot,
												registry: registry, criteria: criteria,
												traversalOptions: context.branch.traversalOptions)
			},
			children: { [traverseBoundChildren] projectedContext in
				traverseBoundChildren(root, originalRoot, registry, projectedContext)
			}
		)
	}

	private func projectedObservation(in root: Root) -> SBJPropertyOverlayRead? {
		SBJEditorProjectedProperty.observation(metadata.value(in: root), override: SBJStructuralType.atomicityOverride(in: metadata.hints))
	}

	private func searchValue(in root: Root) -> Any {
		if let observation = projectedObservation(in: root) {
			return SBJEditorProjectedProperty.value(observation) as Any
		}
		return metadata.value(in: root)
	}

	private func hasChanged(in root: Root, from originalRoot: Root?) -> Bool {
		// Compare the actual visible value, including computed consequences.
		guard let originalRoot else { return true }
		if let current = projectedObservation(in: root), let original = projectedObservation(in: originalRoot) {
			switch (current, original) {
			case (.unavailable, .unavailable): return false
			case (.value(let lhs), .value(let rhs)): return !SBJStructuralCompare.equals(lhs, rhs)
			default: return true
			}
		}
		return !metadata.structurallyEquals(in: root, originalRoot)
	}

	func containsEmptyContent(
		root: Root,
		registry: SBJEditorRegistry
	) -> Bool {
		if let observation = projectedObservation(in: root) {
			return SBJEditorProjectedProperty.value(observation).map { !SBJContentCheck.hasContent($0) } ?? true
		}
		return metadata.containsEmptyContent(
			in: root,
			treatingAsLeaf: { registry.hasCustomEditor($0) }
		)
	}

	func issues(
		root: Root,
		path: [String],
		registry: SBJEditorRegistry,
			traversalOptions: SBJTraversalOptions = .editor
	) -> [SBJEditorCapabilityIssue] {
		collectIssues(root, path, registry, traversalOptions)
	}

	func isIncluded(
		root: Root,
		originalRoot: Root? = nil,
		registry: SBJEditorRegistry,
		criteria: SBJStructuralSearchCriteria,
		traversalOptions: SBJTraversalOptions = .editor
	) -> Bool {
		criteria.includes(
			isChanged: hasChanged(in: root, from: originalRoot),
			containsEmptyContent: containsEmptyContent(root: root, registry: registry),
			matchesSearch: { query in
				SBJEditorSearchMatcher.matches(label: name, value: searchValue(in: root), query: query,
																			traversalOptions: traversalOptions)
			}
		)
	}

	func view(
		root: Binding<Root>,
		originalRoot: Root? = nil,
		registry: SBJEditorRegistry,
		nameOverride: String? = nil,
		focusRequest: SBJEditorFocusRequest? = nil,
		labelIsUnknown: Bool = false,
		context: SBJEditTraversalContext = .root,
		rootValidation: SBJEditorRootValidationResult = .uncomputed,
		applyFiltering: Bool = true,
		headerOnly: Bool = false
	) -> AnyView {
		let changed = context.branch.liveAccess == nil && hasChanged(in: root.wrappedValue, from: originalRoot)
		let contentState = projectedObservation(in: root.wrappedValue).map {
			SBJEditorProjectedProperty.value($0).map { SBJContentCheck.hasContent($0) } ?? false
		} ?? metadata.hasContent(in: root.wrappedValue)
		let invalid: Bool
		if context.branch.liveAccess != nil {
			invalid = false
		} else {
			let rootValidationError = rootValidation.resolving(root.wrappedValue)
			invalid = metadata.validationError(in: root.wrappedValue) != nil
				|| (rootValidationError?.keyPath.contains(property: metadata.keyPath) == true)
		}
		let rowContext = context.withBranch(context.branch.withStatus(
			SBJEditorRowStatus(isChanged: changed, hasContent: contentState, isInvalid: invalid)
		))
		let rendered = makeView(root, originalRoot, registry, nameOverride, focusRequest, labelIsUnknown, rowContext, headerOnly)
			.accessibilityIdentifier(context.itemIdentifier.description)

		if !applyFiltering {
			return AnyView(rendered.id(context.itemIdentifier))
		}

		return AnyView(
			SBJEditorFilteredView(
				content: { AnyView(rendered) },
				isChanged: changed,
				matchesSearch: { query in
					SBJEditorSearchMatcher.matches(label: name, value: searchValue(in: root.wrappedValue), query: query,
																				 traversalOptions: context.branch.traversalOptions)
				},
				containsEmptyContent: {
					containsEmptyContent(root: root.wrappedValue, registry: registry)
				},
				navigationPath: context.navigationPath,
				searchCriteria: context.branch.searchCriteria
			)
			.id(context.itemIdentifier)
		)
	}
}

@MainActor
struct SBJEditorFilteredView: View {
	let content: () -> AnyView
	let isChanged: Bool
	let matchesSearch: (String) -> Bool
	let containsEmptyContent: () -> Bool
	let navigationPath: [String]
	let searchCriteria: SBJStructuralSearchCriteria
	@Environment(SBJEditorPresentationModel.self) private var sbjNavigationModel: SBJEditorPresentationModel?
	private var navigationTarget: SBJEditorNavigationTarget? { sbjNavigationModel?.navigationTarget }

	@ViewBuilder
	var body: some View {
		if navigationTarget?.contains(navigationPath) == true
			|| searchCriteria.includes(
				isChanged: isChanged,
				containsEmptyContent: containsEmptyContent(),
				matchesSearch: matchesSearch
			)
		{
			content()
		}
	}
}
#endif
