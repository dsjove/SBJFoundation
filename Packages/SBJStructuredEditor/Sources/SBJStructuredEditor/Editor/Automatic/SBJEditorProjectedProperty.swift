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
		guard let overlay = value as? any SBJStructuralPropertyOverlay else { return nil }
		return (try? overlay.readOverlay()) ?? .unavailable
	}

	static func text(_ observation: SBJPropertyOverlayRead) -> String {
		switch observation {
		case .unavailable: return "Unavailable"
		case .value(let value): return SBJEditorReadOnlyValue.text(value)
		}
	}

	static func feedbackText(_ observation: SBJPropertyOverlayRead) -> String? {
		guard case .value(let value) = observation else { return nil }
		return SBJEditorReadOnlyValue.text(value)
	}

	static func value(_ observation: SBJPropertyOverlayRead) -> Any? {
		switch observation {
		case .unavailable: return nil
		case .value(let value): return value
		}
	}

	/// Obtain the typed overlay assignment without rendering. Both row
	/// eligibility and the value control use the same projection.
	static func projection<Value>(
		label: String,
		binding: Binding<Value>,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		writable: Bool,
		itemActions: SBJEditorItemActions? = nil
	) -> SBJEditorOverlayProjection? {
		guard let owner = binding.wrappedValue as? any SBJStructuralPropertyOverlay else { return nil }
		return owner.sbjEditorOverlay(
			label: label, current: { binding.wrappedValue as Any },
			assign: writable ? { value in
				if let typed = value as? Value { binding.wrappedValue = typed }
			} : nil,
			registry: registry, context: context, itemActions: itemActions
		)
	}

	static func render<Value>(
		label: String,
		binding: Binding<Value>,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		writable: Bool,
		itemActions: SBJEditorItemActions? = nil
	) -> AnyView? {
		projection(label: label, binding: binding, registry: registry, context: context,
			writable: writable, itemActions: itemActions)?.render()
	}
}

@MainActor
struct SBJEditorOverlayProjection {
	let canAssign: Bool
	let render: () -> AnyView
}

@MainActor
private extension SBJStructuralPropertyOverlay {
	func sbjEditorOverlay(
		label: String,
		current: @escaping () -> Any,
		assign: ((Any) -> Void)?,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		itemActions: SBJEditorItemActions?
	) -> SBJEditorOverlayProjection {
		let overlay = Self.propertyOverlay
		let read: () -> String? = {
			guard let owner = current() as? Self, let result = try? owner.readOverlay() else { return nil }
			return SBJEditorProjectedProperty.feedbackText(result)
		}
		if overlay.readMetadata != nil, let metadata = overlay.writeMetadata {
			var branch = context.branch
			branch.readOnlyInspection = assign == nil
			let binding = Binding<Self>(get: { current() as? Self ?? self }, set: { assign?($0) })
			let visitor = SBJEditorOverlayVisitor(root: binding, label: label, read: read,
				registry: registry, context: context.withBranch(branch), itemActions: itemActions)
			metadata.visitTypedProperty(with: visitor)
			if let projection = visitor.projection { return projection }
		}
		return .init(canAssign: false, render: {
			AnyView(SBJEditorReadOnlyText(label: label, text: read() ?? "Unavailable", context: context, itemActions: itemActions))
		})
	}
}

/// Opening the overlay's typed write metadata gives the normal field the
/// correct operand, constraints and proposal transform. Feedback is independent.
@MainActor
private final class SBJEditorOverlayVisitor<Root: SBJStructuralPropertyOverlay>: @preconcurrency SBJTypedPropertyVisitor {
	private let root: Binding<Root>
	private let label: String
	private let read: () -> String?
	private let registry: SBJEditorRegistry
	private let context: SBJEditTraversalContext
	private let itemActions: SBJEditorItemActions?
	private(set) var projection: SBJEditorOverlayProjection?

	init(
		root: Binding<Root>,
		label: String,
		read: @escaping () -> String?,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext,
		itemActions: SBJEditorItemActions?
	) {
		self.root = root
		self.label = label
		self.read = read
		self.registry = registry
		self.context = context
		self.itemActions = itemActions
	}

	func visit<Value>(_ keyPath: KeyPath<Root, Value>, metadata: SBJPropertyMetadata<Root>) {
		let assignment = SBJEditorAssignment<Value>.property(root: root, keyPath: keyPath, registry: registry, context: context)
		guard assignment.canAssign else { return }
		let configuration = SBJEditFieldConfiguration(metadata: metadata)
		projection = .init(canAssign: true, render: { [root, label, read, registry, context, itemActions] in
			AnyView(SBJEditField(root: root, originalRoot: nil, keyPath: keyPath,
				label: label, propertyName: label, registry: registry, configuration: configuration,
				focusRequest: nil, labelIsUnknown: false, context: context,
				headerOnly: true, itemActions: itemActions, feedback: read, showsNomenclature: false))
		})
	}
}

@MainActor
struct SBJEditorReadOnlyText: View {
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
struct SBJEditorReadOnlyField<Value>: View {
	let label: String
	let value: Value
	let context: SBJEditTraversalContext

	var body: some View {
		SBJEditorReadOnlyText(label: label, text: SBJEditorReadOnlyValue.text(value), context: context)
	}
}

@MainActor
struct SBJEditorNavigationHeader: View {
	let label: String
	let context: SBJEditTraversalContext
	@Environment(SBJEditorPresentationModel.self) private var presentationModel

	var body: some View {
		SBJEditorDisclosureHeader(label, context: context,
			isExpanded: presentationModel.disclosureBinding(for: context))
	}
}
#endif
