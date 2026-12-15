#if DEBUG
import Foundation
import SBJStructure
import Testing
import SBJStructuredSemantics

@MainActor
struct SBJSemanticTransactionTests {
    private final class Store {
        var recipe = SBJStructureSampleModel()
        var revision = 1
        var commits = 0
        var authorization: SBJStructuralMutationAuthorization = .review
        var permitsOperation = true
        var advancesRevision = true

        var version: SBJStructuralDocumentRevision { .init(documentID: "recipe", revision: revision) }

        func coordinator() -> SBJStructuralTransaction<SBJStructureSampleModel> {
            .init(host: .init(read: { [self] in
                .init(id: version.documentID, revision: revision, content: recipe,
                      isolation: .valueSemantic, allowsEditing: true)
            }, commit: { [self] candidate, expected in
                guard expected.version == version, SBJStructuralCompare.equals(recipe, expected.content) else {
                    throw SBJStructuralTransactionError.changedWithoutRevision
                }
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
                       expected: SBJStructuralDocumentRevision, limit: Int, bytes: Int) throws -> SBJStructuralTransactionResult {
        try transaction.stageWrite(path: path, value: value, expected: expected, catalog: catalog,
                                   limit: limit, valueBudget: .init(nodes: 100, bytes: bytes),
                                   authorizeOperation: { store.permitsOperation })
    }

    @Test func exactMemberAssignmentUsesStructuralReviewAndCommit() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try ingredientQuantity(store.recipe)
        let old = store.recipe.ingredients[0].quantity
        let other = store.recipe.ingredients[1].quantity
        let result = try write(transaction, store: store, path: target, value: .decimal(old + 1),
                               expected: store.version, limit: 10_000, bytes: 1_000)
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        #expect(proposal.basedOn == store.version)
        #expect(proposal.differences.contains { $0.identityPath.last == "property:quantity" })
        #expect(store.recipe.ingredients[0].quantity == old)
        #expect(store.commits == 0)
        let receipt = try transaction.resolve(proposal.id, decision: .approve)
        #expect(receipt.disposition == .committed(store.version))
        #expect(store.recipe.ingredients[0].quantity == old + 1)
        #expect(store.recipe.ingredients[1].quantity == other)
        #expect(store.commits == 1)
    }

    @Test func automaticAssignmentUsesSameCoordinator() throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator()
        let result = try write(transaction, store: store, path: path("preparationMinutes"), value: .signed(30),
                               expected: store.version, limit: 10_000, bytes: 1_000)
        guard case .receipt(let receipt) = result else { Issue.record("Expected receipt"); return }
        #expect(receipt.disposition == .committed(store.version))
        #expect(store.recipe.preparationMinutes == 30)
        #expect(store.commits == 1)
    }

    @Test func duplicateMemberAndInexactNameNeverStage() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try ingredientQuantity(store.recipe)
        let inexact = SBJResolvedKeyPath(keys: [target.keys[0], "Not a member", target.keys[2]])
        #expect(throws: SBJPathFailure(path: inexact, reason: .invalidPath)) {
            try write(transaction, store: store, path: inexact, value: .decimal(3), expected: store.version, limit: 10_000, bytes: 1_000)
        }
        store.recipe.ingredients[1].name = store.recipe.ingredients[0].name
        store.revision += 1
        #expect(throws: SBJPathFailure(path: target, reason: .ambiguousPath)) {
            try write(transaction, store: store, path: target, value: .decimal(3), expected: store.version, limit: 10_000, bytes: 1_000)
        }
        #expect(try transaction.pendingProposal() == nil)
        #expect(store.commits == 0)
    }

    @Test func staleRevisionRejectsEvenWhenLiteralPathStillMatches() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try ingredientQuantity(store.recipe), expected = store.version
        store.revision += 1
        #expect(throws: SBJStructuralTransactionError.staleRevision(expected: expected, actual: store.version)) {
            try write(transaction, store: store, path: target, value: .decimal(3), expected: expected, limit: 10_000, bytes: 1_000)
        }
        #expect(store.commits == 0)
    }

    @Test func invalidOperandAndReadOnlyTargetNeverStage() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("preparationMinutes")
        let declaration = try #require(catalog.declarations.first { $0.path == [.property("preparationMinutes")] })
        #expect(throws: SBJPathFailure(path: target, reason: .invalidValue(expectedType: declaration.nomenclature?.semanticType ?? declaration.primaryName))) {
            try write(transaction, store: store, path: target, value: .bool(true), expected: store.version, limit: 10_000, bytes: 1_000)
        }
        let computed = try path("totalCalories")
        #expect(throws: SBJPathFailure(path: computed, reason: .unauthorized)) {
            try write(transaction, store: store, path: computed, value: .signed(10), expected: store.version, limit: 10_000, bytes: 1_000)
        }
        #expect(try transaction.pendingProposal() == nil)
        #expect(store.commits == 0)
    }

    @Test func limitsAndRevokedOperationPermissionAreEnforced() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("preparationMinutes")
        #expect(throws: SBJPathFailure(path: target, reason: .resourceLimit)) {
            try write(transaction, store: store, path: target, value: .signed(30), expected: store.version, limit: 0, bytes: 1_000)
        }
        #expect(throws: SBJPathFailure(path: target, reason: .resourceLimit)) {
            try write(transaction, store: store, path: target, value: .text("oversized"), expected: store.version, limit: 10_000, bytes: 1)
        }
        let result = try write(transaction, store: store, path: target, value: .signed(30), expected: store.version, limit: 10_000, bytes: 1_000)
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        store.permitsOperation = false
        #expect(throws: SBJStructuralTransactionError.prohibited) {
            try transaction.resolve(proposal.id, decision: .approve)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func uncertainCommitIsNotRetriedThroughSemanticAdapter() throws {
        let store = Store(); store.authorization = .automatic; store.advancesRevision = false
        let transaction = store.coordinator(), target = try path("preparationMinutes")
        #expect(throws: SBJStructuralTransactionError.commitIndeterminate) {
            try write(transaction, store: store, path: target, value: .signed(30), expected: store.version, limit: 10_000, bytes: 1_000)
        }
        #expect(transaction.hasIndeterminateCommit)
        #expect(throws: SBJStructuralTransactionError.commitIndeterminate) {
            try write(transaction, store: store, path: target, value: .signed(40), expected: store.version, limit: 10_000, bytes: 1_000)
        }
        #expect(store.commits == 1)
    }
    @Test func moveDestinationsPreserveMemberIdentity() throws {
        let cases: [(SBJSemanticMoveDestination, Int)] = [(.up, 1), (.down, 3), (.first, 0), (.last, 4), (.ordinal(2), 1)]
        for (destination, index) in cases {
            let store = Store(); store.authorization = .automatic
            let original = store.recipe.ingredients.map(\.id)
            let transaction = store.coordinator()
            _ = try transaction.stageMove(collection: path("ingredients"), member: .ordinal(3),
                destination: destination, expected: store.version, catalog: catalog, limit: 10_000)
            var expected = original
            let moved = expected.remove(at: 2)
            expected.insert(moved, at: index)
            #expect(store.recipe.ingredients.map(\.id) == expected)
            #expect(store.commits == 1)
        }
    }

    @Test func insertAndRemoveUseReviewAndPreserveOtherMembers() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        let original = store.recipe.ingredients.map(\.id)
        let result = try transaction.stageInsert(collection: target, ordinal: 2,
            value: .object(["name": .text("Test ingredient")]), expected: store.version,
            catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        #expect(store.recipe.ingredients.map(\.id) == original)
        _ = try transaction.resolve(proposal.id, decision: .approve)
        #expect(store.recipe.ingredients[1].name == "Test ingredient")
        let removal = try transaction.stageRemove(collection: target, member: .ordinal(2),
            expected: store.version, catalog: catalog, limit: 10_000)
        guard case .awaitingReview(let removeProposal) = removal else { Issue.record("Expected review"); return }
        _ = try transaction.resolve(removeProposal.id, decision: .approve)
        #expect(store.recipe.ingredients.map(\.id) == original)
        #expect(store.commits == 2)
    }

    @Test func ordinalSelectionDistinguishesNumericNamesAndDuplicates() throws {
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

    @Test func invalidMoveAndBoundaryMoveDoNotCommit() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        #expect(throws: SBJStructuralCollectionOperationError.invalidIndex) {
            try transaction.stageMove(collection: target, member: .ordinal(1), destination: .ordinal(Int.min),
                expected: store.version, catalog: catalog, limit: 10_000)
        }
        #expect(throws: SBJStructuralTransactionError.noObservableChanges) {
            try transaction.stageMove(collection: target, member: .ordinal(1), destination: .up,
                expected: store.version, catalog: catalog, limit: 10_000)
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func removalRespectsCardinalityAndRevision() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        let original = store.recipe.ingredients.map(\.id)
        #expect(throws: (any Error).self) {
            try transaction.stageRemove(path: target, expected: store.version, catalog: catalog, limit: 10_000)
        }
        let old = store.version
        store.revision += 1
        #expect(throws: SBJStructuralTransactionError.staleRevision(expected: old, actual: store.version)) {
            try transaction.stageRemove(collection: target, member: .ordinal(1), expected: old,
                catalog: catalog, limit: 10_000)
        }
        #expect(store.recipe.ingredients.map(\.id) == original)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func clearOptionalUsesExistingTransaction() throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator()
        _ = try transaction.stageRemove(path: path("optionalServings"), expected: store.version,
            catalog: catalog, limit: 10_000)
        #expect(store.recipe.optionalServings == nil)
        #expect(store.commits == 1)
    }
    @Test func ownershipCapabilitiesAndInsertLimits() throws {
        let store = Store(), transaction = store.coordinator()
        let target = try path("ingredients")
        let nav = SBJPathNavigation(catalog: catalog, source: .snapshot(store.recipe), limit: 10_000)
        let node = try nav.locate(target)
        #expect(node.supportedOwnershipOperations == [.remove, .clear, .insert, .move])
        #expect(throws: SBJStructuralCollectionOperationError.invalidIndex) {
            try transaction.stageInsert(collection: target, ordinal: 0, value: nil,
                expected: store.version, catalog: catalog, limit: 10_000,
                valueBudget: .init(nodes: 100, bytes: 1_000))
        }
        #expect(throws: SBJPathFailure(path: target, reason: .resourceLimit)) {
            try transaction.stageInsert(collection: target, ordinal: 1,
                value: .object(["name": .text("Test ingredient")]), expected: store.version,
                catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1))
        }
        #expect(throws: SBJStructuralTransactionError.prohibited) {
            try transaction.stageMove(collection: target, member: .ordinal(2), destination: .first,
                expected: store.version, catalog: catalog, limit: 10_000, authorizeOperation: { false })
        }
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }
    @Test func nestedOrdinalAddressDistinguishesLiteralNames() throws {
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
        _ = try write(store.coordinator(), store: store, path: target, value: .decimal(old + 1),
                      expected: store.version, limit: 10_000, bytes: 1_000)
        #expect(store.recipe.ingredients[1].quantity == old + 1)
        #expect(store.recipe.ingredients[0].quantity == first)
        let invalid = SBJResolvedKeyPath(components: collection.components + [.ordinal(0)])
        #expect(throws: SBJPathFailure.Reason.invalidPath) { try nav.locate(invalid) }
    }

    @Test func batchUsesStagedOrdinalsAndOneReview() throws {
        let store = Store(), transaction = store.coordinator()
        let collection = try path("ingredients")
        let named = try ingredientQuantity(store.recipe)
        let target = SBJResolvedKeyPath(components: collection.components + [.ordinal(1), .key(named.keys[2])])
        let ids = store.recipe.ingredients.map(\.id)
        let old = store.recipe.ingredients[2].quantity
        let result = try transaction.stageTransformations([
            .move(collection: collection, member: .ordinal(3), destination: .first),
            .write(path: target, value: .decimal(old + 1))
        ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        guard case .awaitingReview(let proposal) = result else { Issue.record("Expected review"); return }
        #expect(store.recipe.ingredients.map(\.id) == ids)
        #expect(store.commits == 0)
        _ = try transaction.resolve(proposal.id, decision: .approve)
        #expect(store.recipe.ingredients[0].id == ids[2])
        #expect(store.recipe.ingredients[0].quantity == old + 1)
        #expect(store.commits == 1)
    }

    @Test func failedBatchDoesNotCommitEarlierOperations() throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator(), collection = try path("ingredients")
        let original = store.recipe.ingredients.map(\.id)
        let missing = SBJResolvedKeyPath(components: collection.components + [.ordinal(999)])
        #expect(throws: SBJPathFailure(path: missing, reason: .invalidPath)) {
            try transaction.stageTransformations([
                .move(collection: collection, member: .ordinal(2), destination: .first),
                .write(path: missing, value: .signed(1))
            ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        }
        #expect(store.recipe.ingredients.map(\.id) == original)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

    @Test func appendAndPrependWithoutReadingCount() throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator(), collection = try path("ingredients")
        let ids = store.recipe.ingredients.map(\.id)
        _ = try transaction.stageTransformations([
            .insert(collection: collection, destination: .last, value: .object(["name": .text("Appended ingredient")])),
            .insert(collection: collection, destination: .first, value: .object(["name": .text("Prepended ingredient")]))
        ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 100, bytes: 1_000))
        #expect(store.recipe.ingredients.first?.name == "Prepended ingredient")
        #expect(store.recipe.ingredients.last?.name == "Appended ingredient")
        #expect(Array(store.recipe.ingredients.dropFirst().dropLast()).map(\.id) == ids)
        #expect(store.commits == 1)
    }

    @Test func batchSharesOperandBudget() throws {
        let store = Store(); store.authorization = .automatic
        let transaction = store.coordinator(), target = try path("preparationMinutes")
        let original = store.recipe.preparationMinutes
        #expect(throws: SBJPathFailure(path: target, reason: .resourceLimit)) {
            try transaction.stageTransformations([
                .write(path: target, value: .signed(30)),
                .write(path: target, value: .signed(40))
            ], expected: store.version, catalog: catalog, limit: 10_000, valueBudget: .init(nodes: 1, bytes: 1_000))
        }
        #expect(store.recipe.preparationMinutes == original)
        #expect(store.commits == 0)
        #expect(try transaction.pendingProposal() == nil)
    }

}
#endif
