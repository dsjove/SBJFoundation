#if DEBUG
import Foundation
import Testing
import SBJStructure

@MainActor
struct SBJStructuralTransactionTests {
    /// A minimal persistence boundary for the shared recipe, not a second domain model.
    @MainActor
    private final class Store {
        enum CommitBehavior { case normal, reject, acceptWithoutRevision, acceptWrongValue, loseReadback }
        var recipe = SBJStructureSampleModel()
        var id = "recipe"
        var revision = 1
        var available = true
        var editable = true
        var policy: SBJStructuralMutationAuthorization = .review
        var permitsOperation = true
        var commitBehavior: CommitBehavior = .normal
        var commits = 0
        var candidateAuthorization: (() -> SBJStructuralMutationAuthorization)?
        var onCommit: (() -> Void)?

        var version: SBJStructuralDocumentRevision { .init(documentID: id, revision: revision) }
        func read() -> SBJStructuralDocument<SBJStructureSampleModel>? {
            guard available else { return nil }
            return .init(id: id, revision: revision, content: recipe, isolation: .valueSemantic, allowsEditing: editable)
        }
        func coordinator() -> SBJStructuralTransaction<SBJStructureSampleModel> {
            coordinator(canCommit: true)
        }
        func coordinator(canCommit: Bool) -> SBJStructuralTransaction<SBJStructureSampleModel> {
            let commit: SBJStructuralTransactionHost<SBJStructureSampleModel>.Commit?
            if canCommit { commit = { [self] candidate, expected in
                commits += 1
                onCommit?()
                guard version == expected.version, SBJStructuralCompare.equals(recipe, expected.content) else {
                    throw StoreError.rejected
                }
                switch commitBehavior {
                case .reject: throw StoreError.rejected
                case .normal: recipe = candidate; revision += 1
                case .acceptWithoutRevision: recipe = candidate
                case .acceptWrongValue: revision += 1
                case .loseReadback: recipe = candidate; revision += 1; available = false
                }
            } } else { commit = nil }
            return .init(host: .init(read: { [self] in read() }, commit: commit,
                                    authorize: { [self] proposal in
                if proposal != nil, let candidateAuthorization { return candidateAuthorization() }
                return policy
            }), options: .all)
        }
    }
    private enum StoreError: Error { case rejected }

    private func proposal(_ result: SBJStructuralTransactionResult) throws -> SBJStructuralTransactionProposal {
        guard case .awaitingReview(let value) = result else { throw StoreError.rejected }
        return value
    }
    private func receipt(_ result: SBJStructuralTransactionResult) throws -> SBJStructuralTransactionReceipt {
        guard case .receipt(let value) = result else { throw StoreError.rejected }
        return value
    }
    private func scale(_ recipe: SBJStructureSampleModel) throws -> SBJStructureSampleModel {
        var candidate = recipe
        _ = try candidate.scaleRecipe(toServings: 8)
        return candidate
    }

    @Test func reviewBindsExactCandidateAndReportsDerivedChanges() throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(transaction.stage(expected: store.version, transform: scale))
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 0)
        #expect(staged.basedOn == store.version)
        #expect(staged.differences.contains { $0.identityPath == ["property:totalCalories"] && $0.after?.isWritableProperty == false })
        #expect(staged.differences.filter { $0.identityPath.first == "property:ingredients" && $0.identityPath.last == "property:quantity" }.count == 5)
        #expect(try transaction.pendingProposal()?.id == staged.id)
        #expect(throws: SBJStructuralTransactionError.unknownProposal) { try transaction.resolve(UUID(), decision: .approve) }
        #expect(throws: SBJStructuralTransactionError.busy) { try transaction.stage(expected: store.version, transform: scale) }
        let result = try transaction.resolve(staged.id, decision: .approve)
        #expect(result.disposition == .committed(store.version))
        #expect(result.proposalID == staged.id)
        #expect(store.recipe.servings == 8)
        #expect(store.recipe.totalCalories == 3_360)
        #expect(store.commits == 1)
        #expect(try transaction.pendingProposal() == nil)
        #expect(throws: SBJStructuralTransactionError.unknownProposal) { try transaction.resolve(staged.id, decision: .approve) }
        #expect(store.commits == 1)
    }

    @Test func rejectionDoesNotCommitAndPermitsAnotherProposal() throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(transaction.stage(expected: store.version, transform: scale))
        #expect(try transaction.resolve(staged.id, decision: .reject).disposition == .rejected)
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 0)
        #expect(try proposal(transaction.stage(expected: store.version, transform: scale)).id != staged.id)
    }

    @Test func automaticCompoundChangeCommitsOnce() throws {
        let store = Store(); store.policy = .automatic
        let transaction = store.coordinator()
        let result = try receipt(transaction.stage(expected: store.version) { current in
            var candidate = try scale(current)
            candidate.preparationMinutes += 10
            return candidate
        })
        #expect(result.disposition == .committed(store.version))
        #expect(store.recipe.servings == 8)
        #expect(store.recipe.preparationMinutes == 30)
        #expect(store.commits == 1)
    }

    @Test func invalidNoOpAndFailedCompoundChangesNeverReachPersistence() throws {
        let store = Store(), transaction = store.coordinator()
        #expect(throws: SBJStructuralTransactionError.noObservableChanges) {
            try transaction.stage(expected: store.version) { $0 }
        }
        #expect(throws: SBJValidationError.self) {
            try transaction.stage(expected: store.version) { current in
                var candidate = current
                candidate.servings = 0
                return candidate
            }
        }
        #expect(throws: StoreError.rejected) {
            try transaction.stage(expected: store.version) { current in
                _ = try scale(current)
                throw StoreError.rejected
            }
        }
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func staleSelectionAndStaleReviewNeverCommit() throws {
        let store = Store(), transaction = store.coordinator()
        let selected = store.version
        store.revision += 1
        #expect(throws: SBJStructuralTransactionError.staleRevision(expected: selected, actual: store.version)) {
            try transaction.stage(expected: selected, transform: scale)
        }
        let staged = try proposal(transaction.stage(expected: store.version, transform: scale))
        store.id = "another recipe"
        #expect(throws: SBJStructuralTransactionError.staleRevision(expected: staged.basedOn, actual: store.version)) {
            try transaction.resolve(staged.id, decision: .approve)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func stateChangedWithoutRevisionIsRejected() throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(transaction.stage(expected: store.version, transform: scale))
        store.recipe.cookingMinutes += 1
        #expect(throws: SBJStructuralTransactionError.changedWithoutRevision) {
            try transaction.resolve(staged.id, decision: .approve)
        }
        #expect(store.commits == 0)
        #expect(store.recipe.servings == 4)
    }

    @Test func capabilityDenialsPreventTransformAndCommit() throws {
        let store = Store()
        var attempted = false
        func transform(_ recipe: SBJStructureSampleModel) throws -> SBJStructureSampleModel {
            attempted = true
            return try scale(recipe)
        }
        let readOnly = store.coordinator(canCommit: false)
        #expect(throws: SBJStructuralTransactionError.prohibited) { try readOnly.stage(expected: store.version, transform: transform) }
        let transaction = store.coordinator()
        store.editable = false
        #expect(throws: SBJStructuralTransactionError.prohibited) { try transaction.stage(expected: store.version, transform: transform) }
        store.editable = true
        store.policy = .prohibited
        #expect(throws: SBJStructuralTransactionError.prohibited) { try transaction.stage(expected: store.version, transform: transform) }
        store.policy = .review
        #expect(throws: SBJStructuralTransactionError.prohibited) {
            try transaction.stage(expected: store.version, authorizeOperation: { false }, transform: transform)
        }
        #expect(!attempted)
        #expect(store.commits == 0)
    }

    @Test func candidateAndOperationPoliciesAreRecheckedAtApproval() throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(transaction.stage(expected: store.version, authorizeOperation: { store.permitsOperation }, transform: scale))
        store.permitsOperation = false
        #expect(throws: SBJStructuralTransactionError.prohibited) { try transaction.resolve(staged.id, decision: .approve) }
        store.permitsOperation = true
        let second = try proposal(transaction.stage(expected: store.version, transform: scale))
        store.candidateAuthorization = { .prohibited }
        #expect(throws: SBJStructuralTransactionError.prohibited) { try transaction.resolve(second.id, decision: .approve) }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func automaticAuthorizationCannotBypassReviewOnPolicyChange() throws {
        let store = Store(), transaction = store.coordinator()
        var checks = 0
        store.candidateAuthorization = { checks += 1; return checks == 1 ? .automatic : .review }
        #expect(throws: SBJStructuralTransactionError.prohibited) { try transaction.stage(expected: store.version, transform: scale) }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func lostOrUnverifiedCommitIsNeverAutomaticallyRetried() throws {
        for behavior in [Store.CommitBehavior.reject, .acceptWithoutRevision, .acceptWrongValue, .loseReadback] {
            let store = Store(); store.commitBehavior = behavior; store.policy = .automatic
            let transaction = store.coordinator()
            #expect(throws: SBJStructuralTransactionError.commitIndeterminate) { try transaction.stage(expected: store.version, transform: scale) }
            #expect(transaction.hasIndeterminateCommit)
            #expect(store.commits == 1)
            #expect(throws: SBJStructuralTransactionError.commitIndeterminate) { try transaction.stage(expected: store.version, transform: scale) }
            #expect(store.commits == 1)
        }
    }

    @Test func reentrantCommitCannotStartAnotherTransaction() throws {
        let store = Store(), transaction = store.coordinator()
        store.policy = .automatic
        var reentrantDenied = false
        store.onCommit = {
            do { _ = try transaction.stage(expected: store.version, transform: scale) }
            catch SBJStructuralTransactionError.busy { reentrantDenied = true }
            catch { Issue.record("Unexpected error: \(error)") }
        }
        defer { store.onCommit = nil }
        _ = try receipt(transaction.stage(expected: store.version, transform: scale))
        #expect(reentrantDenied)
        #expect(store.commits == 1)
    }
}
#endif
