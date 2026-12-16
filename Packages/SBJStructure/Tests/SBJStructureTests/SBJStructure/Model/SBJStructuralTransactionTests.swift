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
        var onCommit: (nonisolated(nonsending) () async -> Void)?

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
                await onCommit?()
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

    @Test func reviewBindsExactCandidateAndReportsDerivedChanges() async throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(await transaction.stage(expected: store.version, transform: scale))
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 0)
        #expect(staged.basedOn == store.version)
        #expect(staged.differences.contains { $0.identityPath == ["property:totalCalories"] && $0.after?.isWritableProperty == false })
        #expect(staged.differences.filter { $0.identityPath.first == "property:ingredients" && $0.identityPath.last == "property:quantity" }.count == 5)
        #expect(try transaction.pendingProposal()?.id == staged.id)
        await #expect(throws: SBJStructuralTransactionError.unknownProposal) { try await transaction.resolve(UUID(), decision: .approve) }
        await #expect(throws: SBJStructuralTransactionError.busy) { try await transaction.stage(expected: store.version, transform: scale) }
        let result = try await transaction.resolve(staged.id, decision: .approve)
        #expect(result.disposition == .committed(store.version))
        #expect(result.proposalID == staged.id)
        #expect(store.recipe.servings == 8)
        #expect(store.recipe.totalCalories == 3_360)
        #expect(store.commits == 1)
        #expect(try transaction.pendingProposal() == nil)
        await #expect(throws: SBJStructuralTransactionError.unknownProposal) { try await transaction.resolve(staged.id, decision: .approve) }
        #expect(store.commits == 1)
    }

    @Test func rejectionDoesNotCommitAndPermitsAnotherProposal() async throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(await transaction.stage(expected: store.version, transform: scale))
        #expect(try await transaction.resolve(staged.id, decision: .reject).disposition == .rejected)
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 0)
        #expect(try proposal(await transaction.stage(expected: store.version, transform: scale)).id != staged.id)
    }

    @Test func automaticCompoundChangeCommitsOnce() async throws {
        let store = Store(); store.policy = .automatic
        let transaction = store.coordinator()
        let result = try receipt(await transaction.stage(expected: store.version) { current in
            var candidate = try scale(current)
            candidate.preparationMinutes += 10
            return candidate
        })
        #expect(result.disposition == .committed(store.version))
        #expect(store.recipe.servings == 8)
        #expect(store.recipe.preparationMinutes == 30)
        #expect(store.commits == 1)
    }

    @Test func invalidNoOpAndFailedCompoundChangesNeverReachPersistence() async throws {
        let store = Store(), transaction = store.coordinator()
        await #expect(throws: SBJStructuralTransactionError.noObservableChanges) {
            try await transaction.stage(expected: store.version) { $0 }
        }
        await #expect(throws: SBJValidationError.self) {
            try await transaction.stage(expected: store.version) { current in
                var candidate = current
                candidate.servings = 0
                return candidate
            }
        }
        await #expect(throws: StoreError.rejected) {
            try await transaction.stage(expected: store.version) { current in
                _ = try scale(current)
                throw StoreError.rejected
            }
        }
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func staleSelectionAndStaleReviewNeverCommit() async throws {
        let store = Store(), transaction = store.coordinator()
        let selected = store.version
        store.revision += 1
        await #expect(throws: SBJStructuralTransactionError.staleRevision(expected: selected, actual: store.version)) {
            try await transaction.stage(expected: selected, transform: scale)
        }
        let staged = try proposal(await transaction.stage(expected: store.version, transform: scale))
        store.id = "another recipe"
        await #expect(throws: SBJStructuralTransactionError.staleRevision(expected: staged.basedOn, actual: store.version)) {
            try await transaction.resolve(staged.id, decision: .approve)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func stateChangedWithoutRevisionIsRejected() async throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(await transaction.stage(expected: store.version, transform: scale))
        store.recipe.cookingMinutes += 1
        await #expect(throws: SBJStructuralTransactionError.changedWithoutRevision) {
            try await transaction.resolve(staged.id, decision: .approve)
        }
        #expect(store.commits == 0)
        #expect(store.recipe.servings == 4)
    }

    @Test func capabilityDenialsPreventTransformAndCommit() async throws {
        let store = Store()
        var attempted = false
        func transform(_ recipe: SBJStructureSampleModel) throws -> SBJStructureSampleModel {
            attempted = true
            return try scale(recipe)
        }
        let readOnly = store.coordinator(canCommit: false)
        await #expect(throws: SBJStructuralTransactionError.prohibited) { try await readOnly.stage(expected: store.version, transform: transform) }
        let transaction = store.coordinator()
        store.editable = false
        await #expect(throws: SBJStructuralTransactionError.prohibited) { try await transaction.stage(expected: store.version, transform: transform) }
        store.editable = true
        store.policy = .prohibited
        await #expect(throws: SBJStructuralTransactionError.prohibited) { try await transaction.stage(expected: store.version, transform: transform) }
        store.policy = .review
        do {
            _ = try await transaction.stage(expected: store.version, authorizeOperation: { false }, transform: transform)
            Issue.record("Expected operation authorization to prohibit staging")
        } catch {
            #expect(error as? SBJStructuralTransactionError == .prohibited)
        }
        #expect(!attempted)
        #expect(store.commits == 0)
    }

    @Test func candidateAndOperationPoliciesAreRecheckedAtApproval() async throws {
        let store = Store(), transaction = store.coordinator()
        let staged = try proposal(await transaction.stage(expected: store.version, authorizeOperation: { store.permitsOperation }, transform: scale))
        store.permitsOperation = false
        await #expect(throws: SBJStructuralTransactionError.prohibited) { try await transaction.resolve(staged.id, decision: .approve) }
        store.permitsOperation = true
        let second = try proposal(await transaction.stage(expected: store.version, transform: scale))
        store.candidateAuthorization = { .prohibited }
        await #expect(throws: SBJStructuralTransactionError.prohibited) { try await transaction.resolve(second.id, decision: .approve) }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func automaticAuthorizationCannotBypassReviewOnPolicyChange() async throws {
        let store = Store(), transaction = store.coordinator()
        var checks = 0
        store.candidateAuthorization = { checks += 1; return checks == 1 ? .automatic : .review }
        await #expect(throws: SBJStructuralTransactionError.prohibited) { try await transaction.stage(expected: store.version, transform: scale) }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func lostOrUnverifiedCommitIsNeverAutomaticallyRetried() async throws {
        for behavior in [Store.CommitBehavior.reject, .acceptWithoutRevision, .acceptWrongValue, .loseReadback] {
            let store = Store(); store.commitBehavior = behavior; store.policy = .automatic
            let transaction = store.coordinator()
            if behavior == .reject {
                do {
                    _ = try await transaction.stage(expected: store.version, transform: scale)
                    Issue.record("Expected a persistence failure")
                } catch let failure as SBJStructuralCommitFailure {
                    #expect(failure.underlyingError is StoreError)
                }
            } else {
                await #expect(throws: SBJStructuralTransactionError.commitIndeterminate) { try await transaction.stage(expected: store.version, transform: scale) }
            }
            #expect(transaction.hasIndeterminateCommit)
            #expect(store.commits == 1)
            await #expect(throws: SBJStructuralTransactionError.commitIndeterminate) { try await transaction.stage(expected: store.version, transform: scale) }
            #expect(store.commits == 1)
        }
    }

    @Test func reentrantCommitCannotStartAnotherTransaction() async throws {
        let store = Store(), transaction = store.coordinator()
        store.policy = .automatic
        var reentrantDenied = false
        store.onCommit = {
            await Task.yield()
            do { _ = try await transaction.stage(expected: store.version, transform: scale) }
            catch SBJStructuralTransactionError.busy { reentrantDenied = true }
            catch { Issue.record("Unexpected error: \(error)") }
        }
        defer { store.onCommit = nil }
        _ = try receipt(await transaction.stage(expected: store.version, transform: scale))
        #expect(reentrantDenied)
        #expect(store.commits == 1)
    }
    @Test func changedDocumentDuringAwaitedCommitPreservesHostFailure() async throws {
        let store = Store(), transaction = store.coordinator()
        store.policy = .automatic
        store.onCommit = {
            await Task.yield()
            store.id = "replacement"
        }
        defer { store.onCommit = nil }
        do {
            _ = try await transaction.stage(expected: store.version, transform: scale)
            Issue.record("Expected the host to reject a replaced document")
        } catch let failure as SBJStructuralCommitFailure {
            #expect(failure.underlyingError is StoreError)
        }
        #expect(transaction.hasIndeterminateCommit)
        #expect(store.recipe.servings == 4)
        #expect(store.commits == 1)
    }

}
#endif
