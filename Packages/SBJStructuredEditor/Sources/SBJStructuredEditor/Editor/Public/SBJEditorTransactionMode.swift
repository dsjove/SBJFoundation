import SBJStructure
#if !os(tvOS) && !os(watchOS)
import SwiftUI
import Foundation
import CoreGraphics

/// Direct editing retains the existing detached comparison baseline.
/// Prospective editing uses live reference owners and single-property prechecks.
public enum SBJEditorTransactionMode {
	case direct
	/// The host supplies the current revision, including owner replacement and
	/// topology changes. All access is serialized on the main actor.
	case prospectiveAutomatic(revision: @MainActor () -> SBJStructuralDocumentRevision?)
}

@MainActor
final class SBJEditorLiveAccess: Hashable {
	let expected: SBJStructuralDocumentRevision?
	private let revision: @MainActor () -> SBJStructuralDocumentRevision?

	init(revision: @escaping @MainActor () -> SBJStructuralDocumentRevision?) {
		self.revision = revision
		self.expected = revision()
	}

	nonisolated static func == (lhs: SBJEditorLiveAccess, rhs: SBJEditorLiveAccess) -> Bool {
		lhs === rhs
	}

	nonisolated func hash(into hasher: inout Hasher) {
		hasher.combine(ObjectIdentifier(self))
	}

	func apply<Root: SBJProspectiveInvariantCheckable, Value: Sendable>(
		owner: Root,
		property: ReferenceWritableKeyPath<Root, Value>,
		value: Value
	) throws {
		guard let expected else { throw SBJProspectiveTransactionError.unavailableProperty }
		let transaction = SBJProspectiveTransaction(
			owner: owner, property: property, revision: { self.revision() },
			authorize: { _ in .automatic }
		)
		guard case .applied = try transaction.stage(value, expected: expected) else {
			throw SBJStructuralTransactionError.prohibited
		}
	}
}

/// A control's draft belongs to a particular live owner and document revision.
struct SBJEditorAssignmentIdentity: Hashable {
	let owner: ObjectIdentifier
	let revision: SBJStructuralDocumentRevision?
}

/// The only boundary at which an editable value acquires a mutation strategy.
/// Its escaping binding callbacks retain main-actor isolation, including when
/// SwiftUI stores the getter or setter independently of the assignment.
@MainActor
struct SBJEditorAssignment<Value> {
	let read: @MainActor () -> Value
	let assign: (@MainActor (Value) throws -> Void)?
	let identity: SBJEditorAssignmentIdentity?

	var canAssign: Bool { assign != nil }

	init(binding: Binding<Value>, writable: Bool) {
		read = { @MainActor in binding.wrappedValue }
		if writable {
			assign = { @MainActor value in binding.wrappedValue = value }
		} else {
			assign = nil
		}
		identity = nil
	}

	init(
		read: @escaping @MainActor () -> Value,
		assign: (@MainActor (Value) throws -> Void)?,
		identity: SBJEditorAssignmentIdentity?
	) {
		self.read = read
		self.assign = assign
		self.identity = identity
	}

	func binding(onFailure: @escaping @MainActor (String?) -> Void) -> Binding<Value> {
		Binding(get: read, set: { @MainActor value in
			do {
				guard let assign else { throw SBJProspectiveTransactionError.unavailableProperty }
				try assign(value)
				onFailure(nil)
			} catch {
				onFailure(error.localizedDescription)
			}
		})
	}

	static func property<Root: SBJStructured>(
		root: Binding<Root>,
		keyPath: KeyPath<Root, Value>,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext
	) -> Self {
		let read: @MainActor () -> Value = { root.wrappedValue[keyPath: keyPath] }
		guard let metadata = Root.propertyMetadata(for: keyPath),
			  metadata.assignment.canAssign(ownerWritable: true),
			  let writable = keyPath as? WritableKeyPath<Root, Value> else {
			return .init(read: read, assign: nil, identity: nil)
		}
		let prepare = registry.valueTransform(for: writable)
		if let access = context.branch.liveAccess {
			guard let owner = root.wrappedValue as? any SBJProspectiveInvariantCheckable,
				  let set = owner.sbjEditorProspectiveSetter(keyPath, valueType: Value.self, access: access) else {
				return .init(read: read, assign: nil, identity: nil)
			}
			return .init(read: read, assign: { value in
				guard let actual = root.wrappedValue as? any SBJProspectiveInvariantCheckable, actual === owner else {
					throw SBJProspectiveTransactionError.unavailableProperty
				}
				try set(prepare(value))
			}, identity: .init(owner: ObjectIdentifier(owner), revision: access.expected))
		}

		// An immutable link cannot replace a value. A reference-writable
		// property can still be changed on the actual detached candidate.
		guard metadata.assignment.canAssign(ownerWritable: context.branch.canReplaceValue) else {
			return .init(read: read, assign: nil, identity: nil)
		}
		if !context.branch.canReplaceValue {
			guard let reference = writable as? ReferenceWritableKeyPath<Root, Value> else {
				return .init(read: read, assign: nil, identity: nil)
			}
			return .init(read: read, assign: { value in
				root.wrappedValue[keyPath: reference] = try prepare(value)
			}, identity: nil)
		}
		return .init(read: read, assign: { value in
			root.wrappedValue[keyPath: writable] = try prepare(value)
		}, identity: nil)
	}
}

/// A non-marker protocol supplies the compiler with a concrete Sendable
/// operand. Only audited, value-semantic editor operands opt in.
private protocol SBJEditorProspectiveOperand: Sendable {}
extension Bool: SBJEditorProspectiveOperand {}
extension String: SBJEditorProspectiveOperand {}
extension Int: SBJEditorProspectiveOperand {}
extension Int8: SBJEditorProspectiveOperand {}
extension Int16: SBJEditorProspectiveOperand {}
extension Int32: SBJEditorProspectiveOperand {}
extension Int64: SBJEditorProspectiveOperand {}
extension UInt: SBJEditorProspectiveOperand {}
extension UInt8: SBJEditorProspectiveOperand {}
extension UInt16: SBJEditorProspectiveOperand {}
extension UInt32: SBJEditorProspectiveOperand {}
extension UInt64: SBJEditorProspectiveOperand {}
extension Double: SBJEditorProspectiveOperand {}
extension Float: SBJEditorProspectiveOperand {}
extension CGFloat: SBJEditorProspectiveOperand {}
extension Decimal: SBJEditorProspectiveOperand {}
extension Date: SBJEditorProspectiveOperand {}
extension URL: SBJEditorProspectiveOperand {}
extension UUID: SBJEditorProspectiveOperand {}
extension Data: SBJEditorProspectiveOperand {}
extension Optional: SBJEditorProspectiveOperand where Wrapped: SBJEditorProspectiveOperand {}

@MainActor
extension SBJProspectiveInvariantCheckable {
	func sbjEditorProspectiveSetter<Value>(
		_ keyPath: AnyKeyPath,
		valueType: Value.Type,
		access: SBJEditorLiveAccess
	) -> (@MainActor (Value) throws -> Void)? {
		guard let operand = Value.self as? any SBJEditorProspectiveOperand.Type else { return nil }
		func setter<Operand: SBJEditorProspectiveOperand>(_: Operand.Type) -> (@MainActor (Value) throws -> Void)? {
			guard let property = keyPath as? ReferenceWritableKeyPath<Self, Operand>,
				  Self.propertyMetadata(for: property)?.assignment == .referenceWritable else { return nil }
			return { value in
				guard let operand = value as? Operand else { throw SBJProspectiveTransactionError.invalidValueType }
				try access.apply(owner: self, property: property, value: operand)
			}
		}
		return setter(operand)
	}

}
#endif
