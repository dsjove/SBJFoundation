#if DEBUG
import Foundation
import SBJStructure
import Testing
import SBJStructuredSemantics

@MainActor
struct SBJSemanticTransactionTests {
    private enum PersistenceError: Error, Equatable { case unavailable }

    private final class Store {
        var recipe = SBJStructureSampleModel()
        var revision = 1
        var commits = 0
        var authorization: SBJStructuralMutationAuthorization = .review
        var permitsOperation = true
        var advancesRevision = true
        var persistenceError: PersistenceError?

        var version: SBJStructuralDocumentRevision { .init(documentID: "recipe", revision: revision) }

        func coordinator() -> SBJStructuralTransaction<SBJStructureSampleModel> {
            .init(host: .init(read: { [self] in
                .init(id: version.documentID, revision: revision, content: recipe,
                      isolation: .valueSemantic, allowsEditing: true)
            }, commit: { [self] candidate, expected in
                guard expected.version == version, SBJStructuralCompare.equals(recipe, expected.content) else {
                    throw SBJStructuralTransactionError.changedWithoutRevision
                }
                if let persistenceError { throw persistenceError }
                recipe = candidate
                commits += 1
                if advancesRevision { revision += 1 }
            }, authorize: { [self] _ in authorization }), options: .all)
        }
    }

    private let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)

    private func path(_ sourceName: String) throws -> SBJResolvedKeyPath {
        .init(keys: [try #require(catalog.declarations.first { $0.path == [.property(sourceName)] }).primaryName])
    }

    private func ingredientQuantity(_ recipe: SBJStructureSampleModel) throws -> SBJResolvedKeyPath {
        let ingredients = try path("ingredients")
        let quantity = try #require(catalog.declarations.first {
            $0.path == [.property("ingredients"), .member, .property("quantity")]
        }).primaryName
        return .init(keys: ingredients.keys + [recipe.ingredients[0].name, quantity])
    }

    private func write(_ transaction: SBJStructuralTransaction<SBJStructureSampleModel>, store: Store,
                       path: SBJResolvedKeyPath, value: SBJSchemaValue,
                       expected: SBJStructuralDocumentRevision, limit: Int, bytes: Int) async throws -> SBJStructuralTransactionResult {
        try await transaction.stageWrite(path: path, value: value, expected: expected, catalog: catalog,
                                   limit: limit, valueBudget: .init(nodes: 100, bytes: bytes),
                                   authorizeOperation: { store.permitsOperation })
    }

    @Test func exactMemberAssignmentUsesStructuralReviewAndCommit() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try ingredientQuantity(store.recipe)
        let old = store.recipe.ingredients[0].quantity
        let other = store.recipe.ingredients[1].quantity
        let result = try await write(transaction, store: store, path: target, value: .decimal(old + 1),
                               expected: store.version, limit: 10_000, bytes: 1_000)
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        #expect(proposal.basedOn == store.version)
        #expect(proposal.differences.contains { $0.identityPath.last == "property:quantity" })
        #expect(store.recipe.ingredients[0].quantity == old)
        #expect(store.commits == 0)
        let receipt = try await transaction.resolve(proposal.id, decision: .approve)
        #expect(receipt.disposition == .committed(store.version))
        #expect(store.recipe.ingredients[0].quantity == old + 1)
        #expect(store.recipe.ingredients[1].quantity == other)
        #expect(store.commits == 1)
    }

    @Test func automaticAssignmentUsesSameCoordinator() async throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator()
        let result = try await write(transaction, store: store, path: path("preparationMinutes"), value: .signed(30),
                               expected: store.version, limit: 10_000, bytes: 1_000)
        guard case .receipt(let receipt) = result else { Issue.record("Expected receipt"); return }
        #expect(receipt.disposition == .committed(store.version))
        #expect(store.recipe.preparationMinutes == 30)
        #expect(store.commits == 1)
    }

    @Test func duplicateMemberAndInexactNameNeverStage() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try ingredientQuantity(store.recipe)
        let inexact = SBJResolvedKeyPath(keys: [target.keys[0], "Not a member", target.keys[2]])
        do {
            _ = try await write(transaction, store: store, path: inexact, value: .decimal(3), expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: inexact, reason: .invalidPath))
        }
        store.recipe.ingredients[1].name = store.recipe.ingredients[0].name
        store.revision += 1
        do {
            _ = try await write(transaction, store: store, path: target, value: .decimal(3), expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: target, reason: .ambiguousPath))
        }
        #expect(try transaction.pendingProposal() == nil)
        #expect(store.commits == 0)
    }

    @Test func staleRevisionRejectsEvenWhenLiteralPathStillMatches() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try ingredientQuantity(store.recipe), expected = store.version
        store.revision += 1
        do {
            _ = try await write(transaction, store: store, path: target, value: .decimal(3), expected: expected, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.staleRevision(expected: expected, actual: store.version))
        }
        #expect(store.commits == 0)
    }

    @Test func invalidOperandAndReadOnlyTargetNeverStage() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("preparationMinutes")
        let declaration = try #require(catalog.declarations.first { $0.path == [.property("preparationMinutes")] })
        do {
            _ = try await write(transaction, store: store, path: target, value: .bool(true), expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: target, reason: .invalidValue(expectedType: declaration.nomenclature?.semanticType ?? declaration.primaryName)))
        }
        let computed = try path("totalCalories")
        do {
            _ = try await write(transaction, store: store, path: computed, value: .signed(10), expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: computed, reason: .unauthorized))
        }
        #expect(try transaction.pendingProposal() == nil)
        #expect(store.commits == 0)
    }

    @Test func limitsAndRevokedOperationPermissionAreEnforced() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("preparationMinutes")
        do {
            _ = try await write(transaction, store: store, path: target, value: .signed(30), expected: store.version, limit: 0, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: target, reason: .resourceLimit))
        }
        do {
            _ = try await write(transaction, store: store, path: target, value: .text("oversized"), expected: store.version, limit: 10_000, bytes: 1)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: target, reason: .resourceLimit))
        }
        let result = try await write(transaction, store: store, path: target, value: .signed(30), expected: store.version, limit: 10_000, bytes: 1_000)
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        store.permitsOperation = false
        do {
            _ = try await transaction.resolve(proposal.id, decision: .approve)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.prohibited)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func uncertainCommitIsNotRetriedThroughSemanticAdapter() async throws {
        let store = Store(); store.authorization = .automatic; store.advancesRevision = false
        let transaction = store.coordinator(), target = try path("preparationMinutes")
        do {
            _ = try await write(transaction, store: store, path: target, value: .signed(30), expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.commitIndeterminate)
        }
        #expect(transaction.hasIndeterminateCommit)
        do {
            _ = try await write(transaction, store: store, path: target, value: .signed(40), expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.commitIndeterminate)
        }
        #expect(store.commits == 1)
    }
    @Test func semanticAssignmentPreservesHostCommitFailure() async throws {
        let store = Store(); store.authorization = .automatic
        store.persistenceError = .unavailable
        let transaction = store.coordinator(), target = try path("preparationMinutes")
        do {
            _ = try await write(transaction, store: store, path: target, value: .signed(30),
                                expected: store.version, limit: 10_000, bytes: 1_000)
            Issue.record("Expected persistence failure")
        } catch let failure as SBJStructuralCommitFailure {
            #expect((failure.underlyingError as? PersistenceError) == .unavailable)
        }
    }

    @Test func moveDestinationsPreserveMemberIdentity() async throws {
        let cases: [(SBJSemanticMoveDestination, Int)] = [(.up, 1), (.down, 3), (.first, 0), (.last, 4), (.ordinal(2), 1)]
        for (destination, index) in cases {
            let store = Store(); store.authorization = .automatic
            let original = store.recipe.ingredients.map(\.id)
            let transaction = store.coordinator()
            _ = try await transaction.stageMove(collection: path("ingredients"), member: .ordinal(3),
                destination: destination, expected: store.version, catalog: catalog, limit: 10_000)
            var expected = original
            let moved = expected.remove(at: 2)
            expected.insert(moved, at: index)
            #expect(store.recipe.ingredients.map(\.id) == expected)
            #expect(store.commits == 1)
        }
    }

    @Test func insertAndRemoveUseReviewAndPreserveOtherMembers() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        let original = store.recipe.ingredients.map(\.id)
        let result = try await transaction.stageInsert(collection: target, ordinal: 2,
            value: .object(["name": .text("Test ingredient")]), expected: store.version,
            catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        #expect(store.recipe.ingredients.map(\.id) == original)
        _ = try await transaction.resolve(proposal.id, decision: .approve)
        #expect(store.recipe.ingredients[1].name == "Test ingredient")
        let removal = try await transaction.stageRemove(collection: target, member: .ordinal(2),
            expected: store.version, catalog: catalog, limit: 10_000)
        guard case .awaitingReview(let removeProposal) = removal else { Issue.record("Expected review"); return }
        _ = try await transaction.resolve(removeProposal.id, decision: .approve)
        #expect(store.recipe.ingredients.map(\.id) == original)
        #expect(store.commits == 2)
    }

    @Test func ordinalSelectionDistinguishesNumericNamesAndDuplicates() async throws {
        let store = Store()
        store.recipe.ingredients[0].name = "2"
        store.recipe.ingredients[1].name = "Duplicate"
        store.recipe.ingredients[2].name = "Duplicate"
        let target = try path("ingredients")
        let nav = SBJPathNavigation(catalog: catalog, source: .snapshot(store.recipe), limit: 10_000)
        let literal = try nav.locateMember(of: target, member: .key("2"))
        let ordinal = try nav.locateMember(of: target, member: .ordinal(2))
        #expect((literal.occurrence?.value as? SBJStructureSampleIngredient)?.id == store.recipe.ingredients[0].id)
        #expect((ordinal.occurrence?.value as? SBJStructureSampleIngredient)?.id == store.recipe.ingredients[1].id)
        #expect(throws: SBJPathFailure.Reason.ambiguousPath) {
            try nav.locateMember(of: target, member: .key("Duplicate"))
        }
    }

    @Test func invalidMoveAndBoundaryMoveDoNotCommit() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        do {
            _ = try await transaction.stageMove(collection: target, member: .ordinal(1), destination: .ordinal(Int.min),
                expected: store.version, catalog: catalog, limit: 10_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralCollectionOperationError) == SBJStructuralCollectionOperationError.invalidIndex)
        }
        do {
            _ = try await transaction.stageMove(collection: target, member: .ordinal(1), destination: .up,
                expected: store.version, catalog: catalog, limit: 10_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.noObservableChanges)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func removalRespectsCardinalityAndRevision() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        let original = store.recipe.ingredients.map(\.id)
        do {
            _ = try await transaction.stageRemove(path: target, expected: store.version, catalog: catalog, limit: 10_000)
            Issue.record("Expected operation to throw")
        } catch {
        }
        let old = store.version
        store.revision += 1
        do {
            _ = try await transaction.stageRemove(collection: target, member: .ordinal(1), expected: old,
                catalog: catalog, limit: 10_000)
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.staleRevision(expected: old, actual: store.version))
        }
        #expect(store.recipe.ingredients.map(\.id) == original)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func clearOptionalUsesExistingTransaction() async throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator()
        _ = try await transaction.stageRemove(path: path("optionalServings"), expected: store.version,
            catalog: catalog, limit: 10_000)
        #expect(store.recipe.optionalServings == nil)
        #expect(store.commits == 1)
    }
    @Test func ownershipCapabilitiesAndInsertLimits() async throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        let nav = SBJPathNavigation(catalog: catalog, source: .snapshot(store.recipe), limit: 10_000)
        let node = try nav.locate(target)
        #expect(node.supportedOwnershipOperations == [.remove, .clear, .insert, .move])
        do {
            _ = try await transaction.stageInsert(collection: target, ordinal: 0, value: nil,
                expected: store.version, catalog: catalog, limit: 10_000,
                valueBudget: .init(nodes: 100, bytes: 1_000))
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralCollectionOperationError) == SBJStructuralCollectionOperationError.invalidIndex)
        }
        do {
            _ = try await transaction.stageInsert(collection: target, ordinal: 1,
                value: .object(["name": .text("Test ingredient")]), expected: store.version,
                catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1))
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: target, reason: .resourceLimit))
        }
        do {
            _ = try await transaction.stageMove(collection: target, member: .ordinal(2), destination: .first,
                expected: store.version, catalog: catalog, limit: 10_000, authorizeOperation: { false })
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJStructuralTransactionError) == SBJStructuralTransactionError.prohibited)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }
    @Test func nestedOrdinalAddressDistinguishesLiteralNames() async throws {
        let store = Store(); store.authorization = .automatic
        store.recipe.ingredients[0].name = "2"
        store.recipe.ingredients[1].name = "Duplicate"
        store.recipe.ingredients[2].name = "Duplicate"
        let named = try ingredientQuantity(store.recipe)
        let collection = try path("ingredients")
        let target = SBJResolvedKeyPath(components: collection.components + [.ordinal(2), .key(named.keys[2])])
        #expect(target.literalKeys == nil)
        #expect(target != SBJResolvedKeyPath(keys: collection.keys + ["2", named.keys[2]]))
        let nav = SBJPathNavigation(catalog: catalog, source: .snapshot(store.recipe), limit: 10_000)
        let old = store.recipe.ingredients[1].quantity
        let first = store.recipe.ingredients[0].quantity
        #expect(try nav.locate(target).occurrence != nil)
        #expect(try nav.describe(target).path == target)
        _ = try await write(store.coordinator(), store: store, path: target, value: .decimal(old + 1),
                      expected: store.version, limit: 10_000, bytes: 1_000)
        #expect(store.recipe.ingredients[1].quantity == old + 1)
        #expect(store.recipe.ingredients[0].quantity == first)
        let invalid = SBJResolvedKeyPath(components: collection.components + [.ordinal(0)])
        #expect(throws: SBJPathFailure.Reason.invalidPath) { try nav.locate(invalid) }
    }

    @Test func batchUsesStagedOrdinalsAndOneReview() async throws {
        let store = Store(), transaction = store.coordinator()
        let collection = try path("ingredients")
        let named = try ingredientQuantity(store.recipe)
        let target = SBJResolvedKeyPath(components: collection.components + [.ordinal(1), .key(named.keys[2])])
        let ids = store.recipe.ingredients.map(\.id)
        let old = store.recipe.ingredients[2].quantity
        let result = try await transaction.stageTransformations([
            .move(collection: collection, member: .ordinal(3), destination: .first),
            .write(path: target, value: .decimal(old + 1))
        ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        #expect(store.recipe.ingredients.map(\.id) == ids)
        #expect(store.commits == 0)
        _ = try await transaction.resolve(proposal.id, decision: .approve)
        #expect(store.recipe.ingredients[0].id == ids[2])
        #expect(store.recipe.ingredients[0].quantity == old + 1)
        #expect(store.commits == 1)
    }

    @Test func failedBatchDoesNotCommitEarlierOperations() async throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator(), collection = try path("ingredients")
        let original = store.recipe.ingredients.map(\.id)
        let missing = SBJResolvedKeyPath(components: collection.components + [.ordinal(999)])
        do {
            _ = try await transaction.stageTransformations([
                .move(collection: collection, member: .ordinal(2), destination: .first),
                .write(path: missing, value: .signed(1))
            ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: missing, reason: .invalidPath))
        }
        #expect(store.recipe.ingredients.map(\.id) == original)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func appendAndPrependWithoutReadingCount() async throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator(), collection = try path("ingredients")
        let ids = store.recipe.ingredients.map(\.id)
        _ = try await transaction.stageTransformations([
            .insert(collection: collection, destination: .last, value: .object(["name": .text("Appended ingredient")])),
            .insert(collection: collection, destination: .first, value: .object(["name": .text("Prepended ingredient")]))
        ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        #expect(store.recipe.ingredients.first?.name == "Prepended ingredient")
        #expect(store.recipe.ingredients.last?.name == "Appended ingredient")
        #expect(Array(store.recipe.ingredients.dropFirst().dropLast()).map(\.id) == ids)
        #expect(store.commits == 1)
    }

    @Test func batchSharesOperandBudget() async throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator(), target = try path("preparationMinutes")
        let original = store.recipe.preparationMinutes
        do {
            _ = try await transaction.stageTransformations([
                .write(path: target, value: .signed(30)),
                .write(path: target, value: .signed(40))
            ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 1, bytes: 1_000))
            Issue.record("Expected operation to throw")
        } catch {
            #expect((error as? SBJPathFailure) == SBJPathFailure(path: target, reason: .resourceLimit))
        }
        #expect(store.recipe.preparationMinutes == original)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

}
#endif
