import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI
import Foundation
import CoreGraphics

/// Present the actual read operand, never the command value as feedback.
@MainActor
enum SBJEditorProjectedProperty {
	static func observation(_ value: Any, override: Bool?) -> SBJPropertyOverlayRead? {
		guard override != false, let overlay = value as? any SBJStructuralPropertyOverlay else { return nil }
		return (try? overlay.readOverlay()) ?? .unavailable
	}

	static func text(_ observation: SBJPropertyOverlayRead) -> String {
		switch observation {
		case .unavailable: return "Unavailable"
		case .value(let value): return SBJEditorReadOnlyValue.text(value)
		}
	}

	static func value(_ observation: SBJPropertyOverlayRead) -> Any? {
		switch observation {
		case .unavailable: return nil
		case .value(let value): return value
		}
	}

	static func render<Value>(
		label: String,
		binding: Binding<Value>,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		writable: Bool,
		itemActions: SBJEditorItemActions? = nil
	) -> AnyView? {
		guard context.branch.atomicityOverride != false,
			  let overlay = binding.wrappedValue as? any SBJStructuralPropertyOverlay else { return nil }
		return overlay.sbjEditorOverlay(
			label: label, current: { binding.wrappedValue as Any },
			assign: writable ? { value in
				guard let typed = value as? Value else { throw SBJProspectiveTransactionError.invalidValueType }
				binding.wrappedValue = typed
			} : nil,
			registry: registry, context: context, itemActions: itemActions
		)
	}

	static func liveField<Root: SBJStructured, Value>(
		label: String,
		root: Binding<Root>,
		keyPath: KeyPath<Root, Value>,
		configuration: SBJEditFieldConfiguration,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		allowWrite: Bool
	) -> AnyView {
		let value = root.wrappedValue[keyPath: keyPath]
		let field = Binding<Value>(get: { root.wrappedValue[keyPath: keyPath] }, set: { _ in })
		if let projected = render(label: label, binding: field, registry: registry, context: context, writable: false) {
			return projected
		}
		if !SBJEditorValueTraversal.isLeaf(Value.self, override: context.branch.atomicityOverride),
		   SBJEditorValueTraversal.isCompound(Value.self) {
			return AnyView(SBJEditorGraphDisclosure(label: label, context: context))
		}
		if allowWrite, let access = context.branch.liveAccess,
		   let owner = root.wrappedValue as? any SBJProspectiveInvariantCheckable,
		   let set: (Value) throws -> Void = owner.sbjEditorProspectiveSetter(keyPath, valueType: Value.self, access: access) {
			return AnyView(SBJEditorCommandRow(label: label, read: {
				SBJEditorReadOnlyValue.text(root.wrappedValue[keyPath: keyPath])
			}, initial: value, configuration: configuration, registry: registry, context: context, set: { proposed in
				guard let current = root.wrappedValue as? any SBJProspectiveInvariantCheckable, current === owner else {
					throw SBJProspectiveTransactionError.unavailableProperty
				}
				try set(proposed)
			}))
		}
		return AnyView(SBJEditorGraphReadOnly(label: label, value: value, context: context))
	}
}

/// The overlay's own typed metadata opens the write operand, not the outer
/// wrapper's Swift type or optional feedback type.
@MainActor
private extension SBJStructuralPropertyOverlay {
	func sbjEditorOverlay(
		label: String,
		current: @escaping () -> Any,
		assign: ((Any) throws -> Void)?,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		itemActions: SBJEditorItemActions?
	) -> AnyView {
		let overlay = Self.propertyOverlay
		let read: () -> String = {
			guard let owner = current() as? Self, let result = try? overlay.read(in: owner) else { return "Unavailable" }
			return SBJEditorProjectedProperty.text(result)
		}
		guard overlay.readMetadata != nil, let metadata = overlay.writeMetadata else {
			return AnyView(SBJEditorGraphText(label: label, text: read(), context: context, itemActions: itemActions))
		}
		let visitor = SBJEditorOverlayVisitor(owner: self, overlay: overlay, label: label,
			read: read, current: current, assign: assign, registry: registry, context: context, itemActions: itemActions)
		metadata.visitTypedProperty(with: visitor)
		return visitor.view ?? AnyView(SBJEditorGraphText(label: label, text: read(), context: context, itemActions: itemActions))
	}
}

@MainActor
private final class SBJEditorOverlayVisitor<Root: SBJStructuralPropertyOverlay>: @preconcurrency SBJTypedPropertyVisitor {
	private let owner: Root
	private let overlay: SBJPropertyOverlay<Root>
	private let label: String
	private let read: () -> String
	private let current: () -> Any
	private let assign: ((Any) throws -> Void)?
	private let registry: SBJEditorRegistry
	private let context: SBJEditTraversalContext
	private let itemActions: SBJEditorItemActions?
	private(set) var view: AnyView?

	init(
		owner: Root,
		overlay: SBJPropertyOverlay<Root>,
		label: String,
		read: @escaping () -> String,
		current: @escaping () -> Any,
		assign: ((Any) throws -> Void)?,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		itemActions: SBJEditorItemActions?
	) {
		self.owner = owner
		self.overlay = overlay
		self.label = label
		self.read = read
		self.current = current
		self.assign = assign
		self.registry = registry
		self.context = context
		self.itemActions = itemActions
	}

	func visit<Value>(_ keyPath: KeyPath<Root, Value>, metadata: SBJPropertyMetadata<Root>) {
		guard let writable = keyPath as? WritableKeyPath<Root, Value> else { return }
		let set: (Value) throws -> Void
		if let access = context.branch.liveAccess {
			guard let live = owner as? any SBJProspectiveInvariantCheckable,
				  let prospective = live.sbjEditorProspectiveSetter(keyPath, valueType: Value.self, access: access) else { return }
			set = { [current] value in
				guard let actual = current() as? any SBJProspectiveInvariantCheckable, actual === live else {
					throw SBJProspectiveTransactionError.unavailableProperty
				}
				try prospective(value)
			}
		} else {
			guard let assign else { return }
			set = { [current, overlay] value in
				guard var root = current() as? Root else { throw SBJProspectiveTransactionError.unavailableProperty }
				try overlay.precheck(value)
				root[keyPath: writable] = value
				try assign(root)
			}
		}
		view = AnyView(SBJEditorCommandRow(label: label, read: read,
			initial: owner[keyPath: keyPath], configuration: .init(metadata: metadata),
			registry: registry, context: context, set: set, itemActions: itemActions))
	}
}

/// Keep commands as local drafts until explicit Apply. A successful setter is
/// not evidence of feedback; the observed value is always read independently.
@MainActor
private struct SBJEditorCommandRow<Value>: View {
	let label: String
	let read: () -> String
	let initial: Value
	let configuration: SBJEditFieldConfiguration
	let registry: SBJEditorRegistry
	let context: SBJEditTraversalContext
	let set: (Value) throws -> Void
	private let itemActions: SBJEditorItemActions?
	@State private var draft: Value? = nil
	@State private var command: ((Value) throws -> Void)? = nil
	@State private var failure: String? = nil
	@State private var showing = false

	init(
		label: String,
		read: @escaping () -> String,
		initial: Value,
		configuration: SBJEditFieldConfiguration,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		set: @escaping (Value) throws -> Void,
		itemActions: SBJEditorItemActions? = nil
	) {
		self.label = label
		self.read = read
		self.initial = initial
		self.configuration = configuration
		self.registry = registry
		self.context = context
		self.set = set
		self.itemActions = itemActions
	}

	var body: some View {
		SBJEditorRow(context: context, trailingActions: itemActions?.trailingView, infoAction: itemActions?.infoLaneView) {
			HStack {
				Text(label)
				Spacer()
				Text(read()).foregroundStyle(.secondary)
				Button("Edit") {
					draft = initial
					command = set
					failure = nil
					showing = true
				}
			}
			.popover(isPresented: $showing) {
				VStack(alignment: .leading, spacing: 12) {
					if let draft {
						SBJValueEditor.makeView(
							label: "Requested value",
							value: Binding(get: { self.draft ?? draft }, set: { self.draft = $0 }),
							registry: registry,
							stringPresentation: configuration.stringPresentation,
							constraints: configuration.constraintProjection,
							dictionaryKeyGenerator: configuration.dictionaryKeyGenerator,
							durationUnits: configuration.durationUnits,
							colorSupportsAlpha: configuration.colorSupportsAlpha,
							unitEditor: configuration.unitEditor,
							unitSystem: configuration.unitSystem,
							collectionInsertable: configuration.collectionInsertable,
							collectionRemovable: configuration.collectionRemovable,
							collectionReorderable: configuration.collectionReorderable,
							collectionItemTitleKey: configuration.collectionItemTitleKey,
							collectionIdentityKeyPath: configuration.collectionIdentityKeyPath,
							context: .root
						)
						if let failure { Text(failure).foregroundStyle(.red) }
						HStack {
							Button("Cancel") { showing = false }
							Spacer()
							Button("Apply " + SBJEditorReadOnlyValue.text(self.draft ?? draft)) {
								do {
									guard let command else { throw SBJProspectiveTransactionError.unavailableProperty }
									try command(self.draft ?? draft)
									showing = false
								} catch {
									failure = error.localizedDescription
								}
							}
							.disabled(configuration.constraintProjection.scalarValidationError(for: self.draft ?? draft) != nil)
						}
					}
				}
				.padding()
				.frame(minWidth: 280)
			}
			.onChange(of: showing) { _, isShowing in
				if !isShowing { draft = nil; command = nil }
			}
		}
	}
}

@MainActor
struct SBJEditorGraphText: View {
	let label: String
	let text: String
	let context: SBJEditTraversalContext
	var itemActions: SBJEditorItemActions? = nil

	var body: some View {
		SBJEditorRow(context: context, trailingActions: itemActions?.trailingView, infoAction: itemActions?.infoLaneView) {
			HStack {
				Text(label)
				Spacer()
				Text(text).foregroundStyle(.secondary).textSelection(.enabled)
			}
		}
	}
}

@MainActor
struct SBJEditorGraphReadOnly<Value>: View {
	let label: String
	let value: Value
	let context: SBJEditTraversalContext

	var body: some View {
		SBJEditorGraphText(label: label, text: SBJEditorReadOnlyValue.text(value), context: context)
	}
}

@MainActor
struct SBJEditorGraphDisclosure: View {
	let label: String
	let context: SBJEditTraversalContext
	@Environment(SBJEditorPresentationModel.self) private var presentationModel

	var body: some View {
		SBJEditorDisclosureHeader(label, context: context,
			isExpanded: presentationModel.disclosureBinding(for: context))
	}
}
#endif
