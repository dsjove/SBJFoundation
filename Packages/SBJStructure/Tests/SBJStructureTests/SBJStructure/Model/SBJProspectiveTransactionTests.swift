import Foundation
import Testing
import SBJLocalization
@testable import SBJStructure

@SBJStructure
private final class LivePowerFixture: SBJProspectiveInvariantCheckable {
	@SBJExclude var enabled = true
	@SBJExclude var assignments = 0
	@SBJExclude private var storedPower = 0.0
	@SBJNumber(range: -100...100)
	var power: Double {
		get { storedPower }
		set { assignments += 1; storedPower = newValue }
	}
	func precheck<Value>(_ property: KeyPath<LivePowerFixture, Value>, setting value: Value,
						 at path: SBJValidationKeyPath) throws {
		guard enabled else { throw SBJValidationError(value, at: path, "disabled") }
	}
}

@Test func prospectiveConstraintsAndOwnerInvariantPrecedeSetter() throws {
	let owner = LivePowerFixture()
	let version = SBJStructuralDocumentRevision(documentID: "live", revision: 1)
	let transaction = SBJProspectiveTransaction(owner: owner, property: \.power,
											 revision: { version }, authorize: { _ in .automatic })
	#expect(throws: SBJValidationError.self) { try transaction.stage(101, expected: version) }
	#expect(owner.assignments == 0)
	owner.enabled = false
	#expect(throws: SBJValidationError.self) { try transaction.stage(100, expected: version) }
	#expect(owner.assignments == 0)
	owner.enabled = true
	let result = try transaction.stage(100, expected: version)
	guard case .applied = result else { Issue.record("Expected assignment"); return }
	#expect(owner.power == 100)
	#expect(owner.assignments == 1)
}

@Test func prospectiveReviewRechecksAndConsumesProposal() throws {
	let owner = LivePowerFixture()
	let version = SBJStructuralDocumentRevision(documentID: "live", revision: 1)
	var current = version
	let transaction = SBJProspectiveTransaction(owner: owner, property: \.power, revision: { current })
	guard case .awaitingReview(let proposal) = try transaction.stage(50, expected: version) else {
		Issue.record("Expected review"); return
	}
	#expect(owner.assignments == 0)
	current = .init(documentID: "live", revision: 2)
	#expect(throws: SBJStructuralTransactionError.self) { try transaction.resolve(proposal.id, decision: .approve) }
	#expect(owner.assignments == 0)
	#expect(throws: SBJStructuralTransactionError.self) { try transaction.resolve(proposal.id, decision: .approve) }
	guard case .awaitingReview(let next) = try transaction.stage(50, expected: current) else {
		Issue.record("Expected review"); return
	}
	_ = try transaction.resolve(next.id, decision: .reject)
	#expect(owner.assignments == 0)
}
