import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// Configuration distilled from structural property metadata for one editor field.
@MainActor
struct SBJEditFieldConfiguration {
	let atomicityOverride: Bool?
	let constraintProjection: SBJConstraintProjection
	let propertyNomenclature: SBJNomenclature?
	let stringPresentation: SBJStringPresentationValue
	let textMaximumLength: Int?
	let integerRange: ClosedRange<Int>?
	let numberRange: ClosedRange<Double>?
	let dateRange: ClosedRange<Date>?
	let durationUnits: ClosedRange<DurationUnit>?
	let colorSupportsAlpha: Bool
	let unitEditor: SBJUnitValueEditorMode
	let unitSystem: MeasurementSystem?
	let collectionInsertable: Bool
	let collectionRemovable: Bool
	let collectionReorderable: Bool
	let collectionElementPresentation: SBJFieldPresentationValue?
	let dictionaryKeyGenerator: SBJDictionaryKeyGenerator?
	let dictionaryPresentation: SBJDictionaryPresentationValue?
	let collectionItemTitleKey: AnyKeyPath?
	let collectionIdentityKeyPath: AnyKeyPath?

	init<Root: SBJStructured>(metadata: SBJPropertyMetadata<Root>?) {
		let projection = SBJConstraintProjection(metadata?.constraints ?? [])
		constraintProjection = projection
		atomicityOverride = SBJStructuralType.atomicityOverride(in: metadata?.hints ?? [])
		propertyNomenclature = metadata?.info
		let stringPresentation = metadata?.hints.compactMap { hint -> SBJStringPresentationValue? in
			if case .stringPresentation(let value) = hint { return value }
			return nil
		}.first
		self.stringPresentation = stringPresentation ?? .init()
		textMaximumLength = projection.textMaximumLength
		integerRange = projection.integerRange
		numberRange = projection.numberRange
		dateRange = projection.dateRange
		durationUnits = metadata?.constraints.compactMap { constraint -> ClosedRange<DurationUnit>? in
			if case .durationRules(let rules) = constraint { return rules.units }
			return nil
		}.first
		colorSupportsAlpha =
			metadata?.hints.compactMap { hint -> Bool? in
				if case .colorPresentation(let value) = hint { return value.alpha }
				return nil
			}.first ?? true
		unitEditor = SBJUsagePolicy.canChangeUnit(metadata?.constraints ?? []) ? .editable : .fixedUnit
		unitSystem = metadata?.constraints.compactMap { constraint -> MeasurementSystem? in
			if case .unitSystem(let system) = constraint { return system }
			return nil
		}.first
		let policy = SBJUsagePolicy.allowedCollectionOperations(
			Set(SBJCollectionOperationKind.allCases),
			hints: metadata?.hints ?? []
		)
		collectionInsertable = policy.contains(.append) && policy.contains(.insertMember) && policy.contains(.insertKey)
		collectionRemovable = policy.contains(.remove) && policy.contains(.removeMember) && policy.contains(.removeKey)
		collectionReorderable = policy.contains(.move)
		dictionaryKeyGenerator = metadata?.dictionaryKeyGenerator
		dictionaryPresentation = metadata?.hints.compactMap { hint -> SBJDictionaryPresentationValue? in
			if case .dictionaryPresentation(let value) = hint { return value }
			return nil
		}.first
		collectionElementPresentation = metadata?.hints.compactMap { hint -> SBJFieldPresentationValue? in
			if case .elementFieldPresentation(let value) = hint { return value }
			return nil
		}.first
		collectionItemTitleKey = metadata.map { SBJStructuralCollectionKeys.title(in: $0.hints) } ?? nil
		collectionIdentityKeyPath = metadata.map { SBJStructuralCollectionKeys.identityKeyPath(in: $0.hints) } ?? nil
	}

	func makeView<Value>(
		label: String,
		value: Binding<Value>,
		originalValue: SBJEditorOriginalValue?,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		itemActions: SBJEditorItemActions?,
		focusRequest: SBJEditorFocusRequest?,
		labelIsUnknown: Bool,
		headerOnly: Bool
	) -> AnyView {
		SBJValueEditor.makeView(
			label: label, value: value, originalValue: originalValue, registry: registry,
			stringPresentation: stringPresentation, constraints: constraintProjection,
			dictionaryKeyGenerator: dictionaryKeyGenerator, textMaximumLength: textMaximumLength,
			integerRange: integerRange, numberRange: numberRange, dateRange: dateRange,
			durationUnits: durationUnits, colorSupportsAlpha: colorSupportsAlpha,
			unitEditor: unitEditor, unitSystem: unitSystem,
			collectionInsertable: collectionInsertable, collectionRemovable: collectionRemovable,
			collectionReorderable: collectionReorderable, collectionItemTitleKey: collectionItemTitleKey,
			collectionIdentityKeyPath: collectionIdentityKeyPath, itemActions: itemActions,
			focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context,
			headerOnly: headerOnly
		)
	}

}

/// A reusable SBJFoundation editor for one bound value.
///
/// Use the binding initializer when the value is not part of an `@SBJStructure`
/// model, or when a hand-built form wants to provide presentation hints directly:
///
/// ```swift
/// SBJEditField("Name", value: $name)
/// ```
///
/// Use the root/key-path initializer for a property on an `SBJMutableStructure`
/// model. That form reuses the property's generated metadata and key-path-specific
/// registry customizations, matching the field rendered by the automatic editor:
///
/// ```swift
/// SBJEditField(root: $recipe, keyPath: \.servings)
/// ```
@MainActor
public struct SBJEditField<Value>: View {
	private let assignment: SBJEditorAssignment<Value>
	private let render: (Binding<Value>, String?) -> AnyView
	private let feedback: (() -> String?)?
	@State private var failure: String? = nil

	/// Common field boundary for ordinary properties, overlay operands and
	/// collection members. The binding is the only route to assignment.
	init(
		assignment: SBJEditorAssignment<Value>,
		feedback: (() -> String?)? = nil,
		render: @escaping (Binding<Value>, String?) -> AnyView
	) {
		self.assignment = assignment
		self.feedback = feedback
		self.render = render
	}

	/// Creates a standalone editor for an arbitrary binding.
	///
	/// This form selects the same stock value editor as the automatic editor, but
	/// it has no model/key-path context. Supply presentation options directly when
	/// a hand-built form needs them.
	public init(
		_ label: String,
		value: Binding<Value>,
		registry: SBJEditorRegistry = .init(),
		textStyle: SBJStringStyle? = nil,
		textMaximumLength: Int? = nil,
		integerRange: ClosedRange<Int>? = nil,
		numberRange: ClosedRange<Double>? = nil,
		dateRange: ClosedRange<Date>? = nil,
		colorSupportsAlpha: Bool = true,
		unitEditor: SBJUnitValueEditorMode = .editable,
		unitSystem: MeasurementSystem? = nil,
		collectionReorderable: Bool = true
	) {
		self.init(assignment: .init(binding: value, writable: true)) { binding, failure in
			SBJValueEditor.makeView(
				label: label,
				value: binding,
				registry: registry,
				textStyle: textStyle,
				textMaximumLength: textMaximumLength,
				integerRange: integerRange,
				numberRange: numberRange,
				dateRange: dateRange,
				colorSupportsAlpha: colorSupportsAlpha,
				unitEditor: unitEditor,
				unitSystem: unitSystem,
				collectionReorderable: collectionReorderable,
				context: .root.withBranch(.init(status: SBJEditorRowStatus().includingAssignmentFailure(failure)))
			)
		}
	}

	/// Creates a model-aware editor for one structured property.
	///
	/// The label and presentation configuration are read from the property's
	/// generated structural metadata. Exact-key-path proposal transforms and whole-line
	/// replacements registered in `registry` are honored as well.
	public init<Root: SBJMutableStructure>(
		root: Binding<Root>,
		keyPath: WritableKeyPath<Root, Value>,
		originalRoot: Root? = nil,
		registry: SBJEditorRegistry = .init()
	) {
		let metadata = Root.propertyMetadata(for: keyPath)
		let label = metadata?.displayName ?? "Value"
		self.init(
			root: root,
			originalRoot: originalRoot,
			keyPath: keyPath,
			label: label,
			propertyName: metadata?.displayName ?? label,
			registry: registry,
			configuration: SBJEditFieldConfiguration(metadata: metadata),
			focusRequest: nil,
			labelIsUnknown: metadata == nil,
			context: .root
		)
	}

	init<Root: SBJStructured>(
		root: Binding<Root>,
		originalRoot: Root?,
		keyPath: KeyPath<Root, Value>,
		label: String,
		propertyName: String,
		registry: SBJEditorRegistry,
		configuration: SBJEditFieldConfiguration,
		focusRequest: SBJEditorFocusRequest?,
		labelIsUnknown: Bool,
		context: SBJEditTraversalContext,
		headerOnly: Bool = false,
		itemActions: SBJEditorItemActions? = nil,
		feedback: (() -> String?)? = nil,
		showsNomenclature: Bool = true
	) {
		let assignment = SBJEditorAssignment<Value>.property(
			root: root, keyPath: keyPath, registry: registry, context: context
		)
		self.init(assignment: assignment, feedback: feedback) { value, failure in
			var branch = context.branch.withAtomicityOverride(configuration.atomicityOverride)
			branch.status = branch.status.includingAssignmentFailure(failure)
			branch.readOnlyInspection = !assignment.canAssign
			let valueContext = context.withBranch(branch)
			let hasOverlay = value.wrappedValue is any SBJStructuralPropertyOverlay
			let defaultContent: AnyView
			if !assignment.canAssign && !hasOverlay {
				defaultContent = AnyView(SBJEditorReadOnlyField(label: label, value: value.wrappedValue, context: valueContext))
			} else {
				defaultContent = configuration.makeView(
					label: label, value: value,
					originalValue: originalRoot.map { SBJEditorOriginalValue($0[keyPath: keyPath]) },
					registry: registry, context: valueContext, itemActions: itemActions,
					focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, headerOnly: headerOnly
				)
			}
			let content: AnyView
			if !hasOverlay, assignment.canAssign,
			   let writable = keyPath as? WritableKeyPath<Root, Value> {
				content = registry.customLineItem(
					keyPath: writable, label: label, binding: value, defaultContent: defaultContent
				) ?? defaultContent
			} else {
				content = defaultContent
			}
			guard showsNomenclature else { return content }
			return AnyView(
				SBJEditorNomenclatureContainer(
					content: content,
					propertyName: propertyName,
					info: configuration.propertyNomenclature,
					caseInfo: { SBJEditorEnumCaseInformation.info(for: value.wrappedValue) },
					branch: branch
				)
				.sbjEditorNavigationAnchor(for: context.navigationPath)
			)
		}
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			render(assignment.binding(onFailure: { failure = $0 }), failure)
			if let feedback = feedback?() {
				Text("Feedback: " + feedback)
					.font(.caption).foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .trailing)
			}
			if let failure {
				Text(failure).font(.caption).foregroundStyle(SBJUIAppearance.invalidColor)
					.frame(maxWidth: .infinity, alignment: .trailing)
			}
		}
		.id(assignment.identity)
		.onChange(of: assignment.identity) { _, _ in failure = nil }
	}
}
#endif
