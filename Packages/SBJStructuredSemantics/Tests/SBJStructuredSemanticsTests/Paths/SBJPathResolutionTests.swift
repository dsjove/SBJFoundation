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
		try SBJPathResolution(navigation: navigation(recipe), limits: .standard, traversalOrder: .ownershipFirst).resolve(keys)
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
		#expect(forward.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
		#expect(backward.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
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
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let resolver = SBJPathResolution(navigation: navigation(recipe), limits: .standard, traversalOrder: order)
			let ambiguous = try resolver.resolve([ingredients, name, quantity])
			#expect(ambiguous.candidates.contains { $0.path == [.key(ingredients), .key(name), .key(quantity)] && !$0.resolved })
			#expect(!ambiguous.candidates.contains { $0.containsResolvedPath(target) })
			// Full coverage does not imply addressability, and a nonaddressable
			// full match still excludes inferior partial evidence.
			#expect(ambiguous.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
		}
		let fresh = SBJStructureSampleModel()
		let limited = try SBJPathResolution(navigation: navigation(fresh), limits: .init(visitedNodes: 10_000, matchingWork: 200_000, candidates: 8, memberKeysPerCandidate: 1)).resolve([ingredients, quantity])
		let first = try #require(limited.candidates.first)
		#expect(!limited.complete && !first.complete && first.resolved)
		let firstName = try #require(fresh.ingredients.map(\.name).sorted().first)
		#expect(first.path == [.key(ingredients), .key(firstName), .key(quantity)])
		let stopped = try SBJPathResolution(navigation: navigation(fresh), limits: .init(visitedNodes: 1, matchingWork: 100, candidates: 8, memberKeysPerCandidate: 8)).resolve([ingredients, quantity])
		#expect(!stopped.complete)
	}

	@Test func fullMatchTierIsSelectedBeforeApplyingCandidateLimit() throws {
		// Use the shared edge sample's literal dictionary keys. The matching
		// owner and other members supply partial evidence, but the selected
		// full candidate fits the limit without truncation.
		var model = SBJStructureSampleEdgeModel()
		model.lookup = ["Target": 1, "Other": 2, "Another": 3]
		let edge = SBJStructuralSemanticCatalog(type: SBJStructureSampleEdgeModel.self, options: .all, maximumDepth: 64)
		let lookup = try #require(edge.declarations.first { $0.path == [.property("lookup")] }).primaryName
		let current = SBJPathNavigation(catalog: edge, source: .snapshot(model), limit: 100)
		let limits = SBJPathResolution.Limits(visitedNodes: 100, matchingWork: 10_000, candidates: 1, memberKeysPerCandidate: 16)
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let resolver = SBJPathResolution(navigation: current, limits: limits, traversalOrder: order)
			let result = try resolver.resolve([lookup, "Target"])
			let candidate = try #require(result.candidates.first)
			#expect(result.candidates.count == 1)
			#expect(candidate.containsResolvedPath(.init(keys: [lookup, "Target"])))
			#expect(candidate.unmatchedKeys.isEmpty)
			#expect(result.searchComplete && result.expansionsComplete)
			#expect(result.unrecognizedKeys.isEmpty)

			// Without a full match, the ranked partial candidates are
			// still available; truncation of that selected tier is real.
			let missing = try resolver.resolve([lookup, "Missing"])
			#expect(missing.matchingCandidates.isEmpty)
			#expect(missing.candidates.count == 1)
			#expect(missing.candidates.first?.unmatchedKeys == ["Missing"])
			#expect(missing.unrecognizedKeys == ["Missing"])
			#expect(!missing.searchComplete)

			let partial = try SBJPathResolution(
				navigation: current,
				limits: .init(visitedNodes: 100, matchingWork: 10_000, candidates: 16, memberKeysPerCandidate: 16),
				traversalOrder: order
			).resolve([lookup, "Missing"])
			#expect(partial.searchComplete)
			#expect(partial.candidates.count > 1)
			#expect(partial.candidates.allSatisfy { $0.unmatchedKeys == ["Missing"] })
		}
	}

	@Test func fullCoverageRetainsReorderedMatchesDespiteDifferentWeights() throws {
		var recipe = SBJStructureSampleModel()
		let substitutions = try title([.property("substitutions")])
		let pantry = try title([.property("pantryByKey")])
		recipe.substitutions = [pantry: "replacement"]
		recipe.pantryByKey = [substitutions: .init(name: "Stored ingredient")]
		let forward = SBJResolvedKeyPath(keys: [substitutions, pantry])
		let backward = SBJResolvedKeyPath(keys: [pantry, substitutions])
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let resolver = SBJPathResolution(
				navigation: navigation(recipe),
				limits: .init(visitedNodes: 10_000, matchingWork: 200_000, candidates: 16, memberKeysPerCandidate: 64),
				traversalOrder: order
			)
			let result = try resolver.resolve([substitutions, pantry])
			let first = try #require(result.candidates.first { $0.containsResolvedPath(forward) })
			let second = try #require(result.candidates.first { $0.containsResolvedPath(backward) })
			#expect(first.weight == 1)
			#expect(second.weight == 0.8)
			#expect(result.candidates.first == first)
			#expect(result.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
		}
	}

	@Test func traversalPolicyOrdersEqualMatchesAndPreservesBothAddresses() throws {
		var recipe = SBJStructureSampleModel()
		let substitutions = try title([.property("substitutions")])
		let tags = try title([.property("tags")])
		// A dictionary member has the same name as a later root sibling.
		// Ownership-first visits the dictionary member first; sibling-first
		// visits the root sibling first. Neither changes coverage or score.
		try #require(substitutions < tags)
		recipe.substitutions = [tags: "replacement"]
		let shallow = SBJResolvedKeyPath(keys: [tags])
		let deep = SBJResolvedKeyPath(keys: [substitutions, tags])
		let current = navigation(recipe)
		let limits = SBJPathResolution.Limits(visitedNodes: 10_000, matchingWork: 200_000, candidates: 64, memberKeysPerCandidate: 64)
		let ownership = try SBJPathResolution(navigation: current, limits: limits, traversalOrder: .ownershipFirst).resolve([tags])
		let sibling = try SBJPathResolution(navigation: current, limits: limits, traversalOrder: .siblingFirst).resolve([tags])
		#expect(ownership.candidates.first?.containsResolvedPath(deep) == true)
		#expect(sibling.candidates.first?.containsResolvedPath(shallow) == true)
		#expect(ownership.candidates.contains { $0.containsResolvedPath(shallow) })
		#expect(sibling.candidates.contains { $0.containsResolvedPath(deep) })
		#expect(ownership.candidates.count == sibling.candidates.count)
		#expect(ownership.candidates.allSatisfy { sibling.candidates.contains($0) })
		#expect(ownership.candidates.allSatisfy { $0.unmatchedKeys.isEmpty && $0.weight == 1 })
		#expect(ownership.searchComplete == sibling.searchComplete)

		// The source-compatible constructor deliberately defaults to
		// ownership-first; both policies report actual candidate truncation.
		#expect(try SBJPathResolution(navigation: current, limits: limits).resolve([tags]) == ownership)
		let capped = SBJPathResolution.Limits(visitedNodes: 10_000, matchingWork: 200_000, candidates: 1, memberKeysPerCandidate: 64)
		let owned = try SBJPathResolution(navigation: current, limits: capped, traversalOrder: .ownershipFirst).resolve([tags])
		let peer = try SBJPathResolution(navigation: current, limits: capped, traversalOrder: .siblingFirst).resolve([tags])
		#expect(owned.candidates.first?.containsResolvedPath(deep) == true)
		#expect(peer.candidates.first?.containsResolvedPath(shallow) == true)
		#expect(!owned.searchComplete && !peer.searchComplete)
		#expect(owned.expansionsComplete && peer.expansionsComplete)
	}

	@Test func siblingFirstFinishesAdmittedPeersBeforeExceedingNodeBudget() throws {
		var recipe = SBJStructureSampleModel()
		let substitutions = try title([.property("substitutions")])
		let tags = try title([.property("tags")])
		recipe.substitutions = [tags: "replacement"]
		let current = navigation(recipe)
		let root = try current.describe(.init(keys: []))
		// Exactly the virtual root and its immediate children fit.
		let limits = SBJPathResolution.Limits(
			visitedNodes: root.children.count + 1, matchingWork: 200_000,
			candidates: 64, memberKeysPerCandidate: 64
		)
		let result = try SBJPathResolution(navigation: current, limits: limits, traversalOrder: .siblingFirst).resolve([tags])
		#expect(result.candidates.contains { $0.containsResolvedPath(.init(keys: [tags])) })
		#expect(!result.candidates.contains { $0.containsResolvedPath(.init(keys: [substitutions, tags])) })
		#expect(!result.searchComplete)
		#expect(result.unrecognizedKeys.isEmpty)
	}

	@Test func siblingFirstRetainsDependentCollectionGrouping() throws {
		var recipe = SBJStructureSampleModel()
		recipe.ingredientBatches = [[.init(name: "Carrot"), .init(name: "Onion")], [.init(name: "Basil")]]
		let batches = try title([.property("ingredientBatches")])
		let quantity = try title([.property("ingredientBatches"), .member, .member, .property("quantity")])
		let current = navigation(recipe)
		let limits = SBJPathResolution.Limits(visitedNodes: 10_000, matchingWork: 200_000, candidates: 64, memberKeysPerCandidate: 64)
		let ownership = try SBJPathResolution(navigation: current, limits: limits, traversalOrder: .ownershipFirst).resolve([batches, quantity])
		let sibling = try SBJPathResolution(navigation: current, limits: limits, traversalOrder: .siblingFirst).resolve([batches, quantity])
		#expect(!ownership.candidates.isEmpty)
		#expect(ownership.candidates.count == sibling.candidates.count)
		#expect(ownership.candidates.allSatisfy { sibling.candidates.contains($0) })
		#expect(ownership.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
		#expect(ownership.searchComplete == sibling.searchComplete)
	}

	@Test func liveResolutionAndDescriptionDoNotEvaluateUnrelatedComputedLeaf() throws {
		let type = SBJStructureSampleEdgeModel.self
		let edge = SBJStructuralSemanticCatalog(type: type, options: .all, maximumDepth: 64)
		let live = SBJPathNavigation(catalog: edge, source: .snapshot(SBJStructureSampleEdgeModel()), limit: 10_000)
		let rank = try #require(edge.declarations.first { $0.path == [.property("rank")] }).primaryName
		let computed = try #require(edge.declarations.first { $0.path == [.property("computed")] }).primaryName
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let resolver = SBJPathResolution(navigation: live, limits: .standard, traversalOrder: order)
			let result = try resolver.resolve([rank.lowercased()])
			#expect(result.candidates.first?.containsResolvedPath(.init(keys: [rank])) == true)
			#expect(try live.describe(.init(keys: [computed])).children.isEmpty)
			let unknown = try resolver.resolve(["not a structural key", "XP"])
			#expect(unknown.candidates.isEmpty)
			#expect(unknown.unrecognizedKeys == ["not a structural key", "XP"])
			let root = try resolver.resolve([])
			#expect(root.candidates.first?.containsResolvedPath(.init(keys: [])) == true)
		}
	}

	@Test func declarationOnlyResolutionDoesNotClaimCompleteRuntimeCoverage() throws {
		let edge = SBJStructuralSemanticCatalog(type: SBJStructureSampleEdgeModel.self)
		let rank = try #require(edge.declarations.first { $0.path == [.property("rank")] }).primaryName
		let current = SBJPathNavigation(catalog: edge, source: .declarations, limit: 100)
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let resolver = SBJPathResolution(navigation: current, limits: .standard, traversalOrder: order)
			let result = try resolver.resolve([rank])
			#expect(result.candidates.contains { $0.containsResolvedPath(.init(keys: [rank])) })
			#expect(result.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
			// A declaration search cannot enumerate runtime collection names.
			#expect(!result.searchComplete)
		}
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
