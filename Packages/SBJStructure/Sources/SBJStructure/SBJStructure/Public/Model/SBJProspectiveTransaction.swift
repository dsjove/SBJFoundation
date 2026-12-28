import Foundation
import SBJLocalization

public enum SBJProspectiveTransactionError: Error, Equatable {
	case invalidValueType, unsupportedValidation, unavailableProperty
}

/// Explicit opt-in to prospective validation of live assignments. Implementations
/// must check owner-dependent business invariants without modifying any state.
/// Existing whole-object invariants are not automatically prospective invariants.
public protocol SBJProspectiveInvariantCheckable: SBJStructured, AnyObject {
	func precheck<Value>(_ property: KeyPath<Self, Value>, setting value: Value,
						 at path: SBJValidationKeyPath) throws
}

public struct SBJProspectiveProposal<Root: AnyObject, Value> {
	public let id: UUID
	public let basedOn: SBJStructuralDocumentRevision
	public let property: ReferenceWritableKeyPath<Root, Value>
	public let proposedValue: Value
}

public enum SBJProspectiveResult<Root: AnyObject, Value> {
	case awaitingReview(SBJProspectiveProposal<Root, Value>)
	/// Setter returned; not a guarantee of physical delivery or readback equality.
	case applied(UUID)
	case rejected(UUID)
}

/// Single-property transaction for a live owner. Confine all calls, owner access,
/// revision changes and callbacks to the same serialized isolation domain.
/// Callbacks and prechecks must be effect-free and must not suspend. The revision
/// must cover relevant state and owner replacement. Values must be stable value
/// snapshots (Sendable alone does not guarantee this). No rollback is promised.
public final class SBJProspectiveTransaction<Root: SBJProspectiveInvariantCheckable, Value: Sendable> {
	public typealias Proposal = SBJProspectiveProposal<Root, Value>
	public typealias Result = SBJProspectiveResult<Root, Value>
	private let owner: Root
	private let property: ReferenceWritableKeyPath<Root, Value>
	private let revision: () -> SBJStructuralDocumentRevision?
	private let authorize: (Proposal) -> SBJStructuralMutationAuthorization
	private var pending: Proposal?
	private var busy = false

	public init(owner: Root, property: ReferenceWritableKeyPath<Root, Value>,
				revision: @escaping () -> SBJStructuralDocumentRevision?,
				authorize: @escaping (Proposal) -> SBJStructuralMutationAuthorization = { _ in .review }) {
		self.owner = owner
		self.property = property
		self.revision = revision
		self.authorize = authorize
	}

	public func stage(_ value: Value, expected: SBJStructuralDocumentRevision) throws -> Result {
		try begin()
		defer { busy = false }
		guard pending == nil else { throw SBJStructuralTransactionError.busy }
		let proposal = Proposal(id: UUID(), basedOn: expected, property: property, proposedValue: value)
		try check(proposal)
		switch authorize(proposal) {
		case .prohibited: throw SBJStructuralTransactionError.prohibited
		case .review:
			try check(proposal)
			pending = proposal
			return .awaitingReview(proposal)
		case .automatic: return try apply(proposal, automatic: true)
		}
	}

	public func resolve(_ id: UUID, decision: SBJStructuralReviewDecision) throws -> Result {
		try begin()
		defer { busy = false }
		guard let proposal = pending, proposal.id == id else { throw SBJStructuralTransactionError.unknownProposal }
		pending = nil
		if decision == .reject { return .rejected(id) }
		return try apply(proposal, automatic: false)
	}

	private func begin() throws {
		guard !busy else { throw SBJStructuralTransactionError.busy }
		busy = true
	}

	private func check(_ proposal: Proposal) throws {
		let actual = revision()
		guard actual == proposal.basedOn else {
			throw SBJStructuralTransactionError.staleRevision(expected: proposal.basedOn, actual: actual)
		}
		guard let metadata = Root.propertyMetadata(for: property), metadata.assignment == .referenceWritable else {
			throw SBJProspectiveTransactionError.unavailableProperty
		}
		try metadata.precheck(proposal.proposedValue)
		try owner.precheck(property, setting: proposal.proposedValue, at: .root)
	}

	private func apply(_ proposal: Proposal, automatic: Bool) throws -> Result {
		let policy = authorize(proposal)
		guard policy != .prohibited, !automatic || policy == .automatic else {
			throw SBJStructuralTransactionError.prohibited
		}
		try check(proposal)
		try Task.checkCancellation()
		owner[keyPath: property] = proposal.proposedValue
		return .applied(proposal.id)
	}
}
