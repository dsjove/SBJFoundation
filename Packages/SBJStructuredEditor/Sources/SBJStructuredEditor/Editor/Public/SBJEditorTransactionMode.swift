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
	private let expected: SBJStructuralDocumentRevision?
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
	) -> ((Value) throws -> Void)? {
		guard let operand = Value.self as? any SBJEditorProspectiveOperand.Type else { return nil }
		func setter<Operand: SBJEditorProspectiveOperand>(_: Operand.Type) -> ((Value) throws -> Void)? {
			guard let property = keyPath as? ReferenceWritableKeyPath<Self, Operand> else { return nil }
			return { value in
				guard let operand = value as? Operand else { throw SBJProspectiveTransactionError.invalidValueType }
				try access.apply(owner: self, property: property, value: operand)
			}
		}
		return setter(operand)
	}
}
#endif
