#if DEBUG
import SBJStructure
import Testing
@testable import SBJStructuredSemantics

@Suite("Weighted ordered-path resolution")
struct SBJPathResolutionTests {
    private let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)

    private func title(_ path: SBJDeclarationPath) throws -> String {
        try #require(catalog.declarations.first { $0.path == path }).primaryName
    }

    private func navigation(_ recipe: SBJStructureSampleModel) -> SBJPathNavigation {
        .init(catalog: catalog, source: .snapshot(recipe), limit: 10_000)
    }

    private func resolve(_ keys: [String], in recipe: SBJStructureSampleModel) throws -> SBJResolutionResult {
        try SBJPathResolution(navigation: navigation(recipe), limits: .standard).resolve(keys)
    }

    @Test func caseInsensitiveReorderedFullMatchOutranksPartialCandidates() throws {
        let recipe = SBJStructureSampleModel()
        let ingredients = try title([.property("ingredients")])
        let quantity = try title([.property("ingredients"), .member, .property("quantity")])
        let name = recipe.ingredients[0].name
        let path = SBJResolvedKeyPath(keys: [ingredients, name, quantity])
        let forward = try resolve([ingredients, name.lowercased(), quantity.lowercased()], in: recipe)
        let exact = try #require(forward.candidates.first)
        #expect(exact.containsResolvedPath(path))
        #expect(exact.weight == 1)
        #expect(exact.unmatchedKeys.isEmpty)
        let backward = try resolve([quantity.lowercased(), name.uppercased(), ingredients], in: recipe)
        let reversed = try #require(backward.candidates.first)
        #expect(reversed.containsResolvedPath(path))
        #expect(reversed.unmatchedKeys.isEmpty)
        #expect(reversed.weight < exact.weight)
        #expect(backward.unrecognizedKeys.isEmpty)
    }

    @Test func leadingRootTitleIsOptionalOrientationAndDoesNotAffectRanking() throws {
        var recipe = SBJStructureSampleModel()
        let root = try title([])
        let ingredients = try title([.property("ingredients")])
        let quantity = try title([.property("ingredients"), .member, .property("quantity")])
        let relative = [ingredients, recipe.ingredients[0].name, quantity]
        let plain = try resolve(relative, in: recipe)
        let qualified = try resolve(["  " + root.uppercased() + "  "] + relative, in: recipe)
        #expect(qualified.candidates.map(\.path) == plain.candidates.map(\.path))
        #expect(qualified.candidates.map(\.weight) == plain.candidates.map(\.weight))
        #expect(qualified.candidates.first?.unmatchedKeys.isEmpty == true)
        #expect(qualified.unrecognizedKeys.isEmpty)
        let rootOnly = try resolve([root], in: recipe)
        #expect(rootOnly.candidates.count == 1)
        #expect(rootOnly.candidates.first?.containsResolvedPath(.init(keys: [])) == true)
        let unknown = try resolve([root, "not a structural key"], in: recipe)
        #expect(unknown.candidates.isEmpty)
        #expect(unknown.unrecognizedKeys == ["not a structural key"])

        // The same literal later in the request can name a real member.
        recipe.substitutions = [root: "value"]
        let substitutions = try title([.property("substitutions")])
        let namedMember = try resolve([root, substitutions, root], in: recipe)
        #expect(namedMember.candidates.first?.containsResolvedPath(.init(keys: [substitutions, root])) == true)
        #expect(namedMember.candidates.first?.unmatchedKeys.isEmpty == true)
    }

    @Test func collectionAlternativesShareTheCompletePrefixAndSuffix() throws {
        let recipe = SBJStructureSampleModel()
        let ingredients = try title([.property("ingredients")])
        let quantity = try title([.property("ingredients"), .member, .property("quantity")])
        let result = try resolve([ingredients, quantity], in: recipe)
        let expected: [SBJResolutionComponent] = [.key(ingredients), .alternatives(recipe.ingredients.map(\.name).sorted()), .key(quantity)]
        let candidate = try #require(result.candidates.first { $0.path == expected })
        #expect(candidate.weight == 1 && candidate.resolved)
        for item in recipe.ingredients {
            #expect(candidate.containsResolvedPath(.init(keys: [ingredients, item.name, quantity])))
        }
        #expect(!candidate.containsResolvedPath(.init(keys: [ingredients, quantity])))
    }

    @Test func dependentNestedCollectionsNeverInventCrossOwnerCombinations() throws {
        var recipe = SBJStructureSampleModel()
        recipe.ingredientBatches = [[.init(name: "Carrot"), .init(name: "Onion")], [.init(name: "Basil")]]
        let batches = try title([.property("ingredientBatches")])
        let quantity = try title([.property("ingredientBatches"), .member, .member, .property("quantity")])
        let owners = try navigation(recipe).describe(.init(keys: [batches])).children
        #expect(owners.count == 2)
        let a = try #require(owners.first), b = try #require(owners.last)
        let result = try resolve([batches, quantity], in: recipe)
        let expected: [SBJResolutionComponent] = [.key(batches), .branches([a: [.alternatives(["Carrot", "Onion"])], b: [.key("Basil")]]), .key(quantity)]
        let candidate = try #require(result.candidates.first { $0.path == expected })
        #expect(candidate.resolved)
        #expect(candidate.containsResolvedPath(.init(keys: [batches, a, "Carrot", quantity])))
        #expect(candidate.containsResolvedPath(.init(keys: [batches, b, "Basil", quantity])))
        #expect(!candidate.containsResolvedPath(.init(keys: [batches, a, "Basil", quantity])))
        #expect(!candidate.containsResolvedPath(.init(keys: [batches, b, "Onion", quantity])))
    }

    @Test func unknownRuntimeNameIsReportedAlongsideActualMemberAlternatives() throws {
        let recipe = SBJStructureSampleModel()
        let ingredients = try title([.property("ingredients")])
        let quantity = try title([.property("ingredients"), .member, .property("quantity")])
        let typo = "Red bell pepr"
        let result = try resolve([ingredients, typo, quantity], in: recipe)
        #expect(result.unrecognizedKeys == [typo])
        let path = SBJResolvedKeyPath(keys: [ingredients, recipe.ingredients[0].name, quantity])
        let candidate = try #require(result.candidates.first { $0.containsResolvedPath(path) })
        #expect(candidate.unmatchedKeys == [typo])
        let memberHints = try resolve([ingredients, typo], in: recipe)
        let member = SBJResolvedKeyPath(keys: [ingredients, recipe.ingredients[0].name])
        #expect(memberHints.candidates.contains { $0.containsResolvedPath(member) && $0.unmatchedKeys == [typo] })
        // Literal names, not a spelling repair or alias transformation.
        #expect(!candidate.containsResolvedPath(.init(keys: [ingredients, typo, quantity])))
    }

    @Test func duplicateNamesDoNotBecomeExecutableAndProjectionLimitsAreExplicit() throws {
        var recipe = SBJStructureSampleModel()
        let ingredients = try title([.property("ingredients")])
        let quantity = try title([.property("ingredients"), .member, .property("quantity")])
        let name = recipe.ingredients[0].name
        recipe.ingredients[1].name = name
        let target = SBJResolvedKeyPath(keys: [ingredients, name, quantity])
        let ambiguous = try resolve([ingredients, name, quantity], in: recipe)
        #expect(ambiguous.candidates.contains { $0.path == [.key(ingredients), .key(name), .key(quantity)] && !$0.resolved })
        #expect(!ambiguous.candidates.contains { $0.containsResolvedPath(target) })
        let fresh = SBJStructureSampleModel()
        let limited = try SBJPathResolution(navigation: navigation(fresh), limits: .init(visitedNodes: 10_000, matchingWork: 200_000, candidates: 8, memberKeysPerCandidate: 1)).resolve([ingredients, quantity])
        let first = try #require(limited.candidates.first)
        #expect(!limited.complete && !first.complete && first.resolved)
        let firstName = try #require(fresh.ingredients.map(\.name).sorted().first)
        #expect(first.path == [.key(ingredients), .key(firstName), .key(quantity)])
        let stopped = try SBJPathResolution(navigation: navigation(fresh), limits: .init(visitedNodes: 1, matchingWork: 100, candidates: 8, memberKeysPerCandidate: 8)).resolve([ingredients, quantity])
        #expect(!stopped.complete)
    }

    @Test func liveResolutionAndDescriptionDoNotEvaluateUnrelatedComputedLeaf() throws {
        let type = SBJStructureSampleEdgeModel.self
        let edge = SBJStructuralSemanticCatalog(type: type, options: .all, maximumDepth: 64)
        let live = SBJPathNavigation(catalog: edge, source: .snapshot(SBJStructureSampleEdgeModel()), limit: 10_000)
        let rank = try #require(edge.declarations.first { $0.path == [.property("rank")] }).primaryName
        let computed = try #require(edge.declarations.first { $0.path == [.property("computed")] }).primaryName
        let resolver = SBJPathResolution(navigation: live, limits: .standard)
        let result = try resolver.resolve([rank.lowercased()])
        #expect(result.candidates.first?.containsResolvedPath(.init(keys: [rank])) == true)
        #expect(try live.describe(.init(keys: [computed])).children.isEmpty)
        let unknown = try resolver.resolve(["not a structural key", "XP"])
        #expect(unknown.candidates.isEmpty)
        #expect(unknown.unrecognizedKeys == ["not a structural key", "XP"])
        let root = try resolver.resolve([])
        #expect(root.candidates.first?.containsResolvedPath(.init(keys: [])) == true)
    }

    @Test func literalDictionaryKeyIsAnOrdinaryExactPathComponent() throws {
        var recipe = SBJStructureSampleModel()
        recipe.substitutions = ["": "empty", "*": "star", "a/b~c": "punctuation"]
        let substitutions = try title([.property("substitutions")])
        for key in recipe.substitutions.keys {
            let result = try resolve([substitutions, key], in: recipe)
            #expect(result.candidates.first?.containsResolvedPath(.init(keys: [substitutions, key])) == true)
        }
    }
}
#endif
