#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredSemantics

@Suite("Exact ordered-path navigation")
struct SBJPathNavigationTests {
	private let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
	private let edgeCatalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleEdgeModel.self, options: .all, maximumDepth: 64)

	private func title(_ steps: SBJDeclarationPath, catalog: SBJStructuralSemanticCatalog) throws -> String {
		try #require(catalog.declarations.first { $0.path == steps }).primaryName
	}

	private func navigation(_ recipe: SBJStructureSampleModel) -> SBJPathNavigation {
		.init(catalog: catalog, source: .snapshot(recipe), limit: 10_000)
	}

	@Test func staticMetadataUsesOnlyImmediatePrimaryNames() throws {
		let navigation = SBJPathNavigation(catalog: edgeCatalog, source: .declarations, limit: 10_000)
		let root = try navigation.describe(.init(keys: []))
		let rank = try title([.property("rank")], catalog: edgeCatalog)
		let computed = try title([.property("computed")], catalog: edgeCatalog)
		#expect(root.complete)
		#expect(root.children.contains(rank))
		#expect(root.children.contains(computed))
		#expect(root.children.count == edgeCatalog.declarations.filter { $0.path.count == 1 }.count)
		#expect(!root.children.contains("runtime immutable value"))
		let rankPath = SBJResolvedKeyPath(keys: [rank])
		let description = try navigation.describe(rankPath)
		#expect(description.path == rankPath)
		#expect(description.nomenclature == SBJStructureSampleEdgeModel.rankNomenclature)
		#expect(description.children.isEmpty)
		// The shared edge sample's computed getter traps if evaluated. Static
		// descriptions and root enumeration must not evaluate it.
		#expect(try navigation.describe(.init(keys: [computed])).children.isEmpty)
		for invalid in ["rank", rank.lowercased(), SBJStructureSampleEdgeModel.rankNomenclature.aliases[0]] {
			#expect(throws: SBJPathFailure.Reason.invalidPath) {
				try navigation.locate(.init(keys: [invalid]))
			}
		}
		// Even live root enumeration does not visit sibling getters.
		let live = SBJPathNavigation(catalog: edgeCatalog, source: .snapshot(SBJStructureSampleEdgeModel()), limit: 10_000)
		#expect(try live.describe(.init(keys: [])).children == root.children)
		#expect(try live.locate(rankPath).occurrence?.value as? Int == 9)
	}

	@Test func memberNamesDoNotMaterializeChildValuesOrSummaries() throws {
		let live = SBJPathNavigation(catalog: edgeCatalog, source: .snapshot(SBJStructureSampleEdgeModel()), limit: 10_000)
		let path = SBJResolvedKeyPath(keys: [])
		var budget = SBJRuntimeEvidenceBudget(nodes: 1000, bytes: 100000)
		// The sample's computed property traps if materialized.
		let projection = try live.project(path, information: [.value, .possessions],
			maximumDepth: 1, descendantInformation: [], budget: &budget)
		let members = try #require(projection.possessions)
		#expect(projection.value == .notApplicable)
		#expect(projection.summary == nil)
		#expect(projection.possessionsComplete == true)
		#expect(members.map(\.name) == (try live.describe(path)).children)
		#expect(members.allSatisfy { $0.value == .notRequested && $0.summary == nil && $0.possessions == nil })
	}

	@Test func methodDescriptionIsOptInAndUsesDeclaredParameters() throws {
		let navigation = navigation(SBJStructureSampleModel())
		let root = SBJResolvedKeyPath(keys: [])
		let ordinary = try navigation.describe(root)
		#expect(ordinary.methods.isEmpty)
		let method = try #require(catalog.methods(at: []).first { $0.definition.sourceName == "requestRecipePrint" })
		let described = try navigation.describe(root, includingMethods: { $0.definition.identifier == method.definition.identifier })
		#expect(described.children == ordinary.children)
		#expect(described.methods == [SBJPathMethodDescription(method)])
		#expect(described.methods.first?.parameters.count == method.definition.parameters.count)
	}

	@Test func runtimeCollectionNamesAreNotStaticDeclarations() throws {
		let navigation = SBJPathNavigation(catalog: catalog, source: .declarations, limit: 10_000)
		let ingredients = try title([.property("ingredients")], catalog: catalog)
		let description = try navigation.describe(.init(keys: [ingredients]))
		#expect(description.children.isEmpty)
		#expect(!description.complete)
		#expect(throws: SBJPathFailure.Reason.unavailable) {
			try navigation.locate(.init(keys: [ingredients, "Red bell pepper"]))
		}
		let garnish = try title([.property("garnish")], catalog: catalog)
		let name = try title([.property("garnish"), .optionalMember, .property("name")], catalog: catalog)
		#expect(try navigation.describe(.init(keys: [garnish])).children.contains(name))
		#expect(try navigation.locate(.init(keys: [garnish, name])).declaration.path == [.property("garnish"), .optionalMember, .property("name")])
		#expect(try navigation.locate(.init(keys: [garnish, name])).occurrence == nil)
	}

	@Test func exactArraySelectionAndDuplicateNames() throws {
		var recipe = SBJStructureSampleModel()
		let ingredientsPath: SBJDeclarationPath = [.property("ingredients")]
		let quantityPath = ingredientsPath + [.member, .property("quantity")]
		let ingredients = try title(ingredientsPath, catalog: catalog)
		let quantity = try title(quantityPath, catalog: catalog)
		let first = recipe.ingredients[0]
		let path = SBJResolvedKeyPath(keys: [ingredients, first.name, quantity])
		let current = navigation(recipe)
		let description = try current.describe(.init(keys: [ingredients]))
		#expect(description.children == recipe.ingredients.map(\.name))
		#expect(description.complete)
		let target = try current.locate(path)
		#expect(target.declaration.path == quantityPath)
		#expect(target.occurrence?.value as? Decimal == first.quantity)
		#expect(target.occurrence?.members.last?.title == first.name)
		#expect(target.occurrence?.isPositional == false)
		// Exact traversal must not implicitly expand the omitted member slot.
		#expect(throws: SBJPathFailure.Reason.invalidPath) {
			try current.locate(.init(keys: [ingredients, quantity]))
		}
		#expect(throws: SBJPathFailure.Reason.invalidPath) {
			try current.locate(.init(keys: [ingredients, first.name.lowercased(), quantity]))
		}
		recipe.ingredients[1].name = first.name
		let duplicate = navigation(recipe)
		#expect(try duplicate.describe(.init(keys: [ingredients])).children.filter { $0 == first.name }.count == 2)
		#expect(throws: SBJPathFailure.Reason.ambiguousPath) { try duplicate.locate(path) }
		recipe.ingredients[0].name = "Renamed ingredient"
		recipe.ingredients[1].name = "Different ingredient"
		#expect(throws: SBJPathFailure.Reason.invalidPath) { try navigation(recipe).locate(path) }
	}

	@Test func dictionaryKeysAreLiteralAndNamedMembersCanBeAmbiguous() throws {
		var recipe = SBJStructureSampleModel()
		recipe.substitutions = ["*": "Star", "0": "Zero", "a/b~c": "Slash", "": "Empty key"]
		let current = navigation(recipe)
		let path: SBJDeclarationPath = [.property("substitutions")]
		let substitutions = try title(path, catalog: catalog)
		let keys = try current.describe(.init(keys: [substitutions]))
		#expect(Set(keys.children) == Set(recipe.substitutions.keys))
		for (key, value) in recipe.substitutions {
			let target = try current.locate(.init(keys: [substitutions, key]))
			#expect(target.declaration.path == path + [.member, .dictionaryValue])
			#expect(target.occurrence?.value as? String == value)
			#expect(target.occurrence?.members.last?.dictionaryKey as? String == key)
		}
		let pantry = try title([.property("pantryByID")], catalog: catalog)
		// Existing SBJStructure policy uses the configured member title, not
		// the storage key, for the canonical human-facing path.
		#expect(try current.describe(.init(keys: [pantry])).children == ["Olive oil", "Olive oil"])
		#expect(throws: SBJPathFailure.Reason.ambiguousPath) {
			try current.locate(.init(keys: [pantry, "Olive oil"]))
		}
		#expect(throws: SBJPathFailure.Reason.invalidPath) {
			try current.locate(.init(keys: [pantry, "stock-001"]))
		}
		let choices = try title([.property("garnishChoices")], catalog: catalog)
		#expect(throws: SBJPathFailure.Reason.ambiguousPath) {
			try current.locate(.init(keys: [choices, "Parsley"]))
		}
		#expect(try current.locate(.init(keys: [choices, "Basil"])).occurrence?.value is SBJStructureSampleIngredient)
	}

	@Test func nestedCollectionsPreserveTheirSelectedOwner() throws {
		let recipe = SBJStructureSampleModel()
		let current = navigation(recipe)
		let batchesPath: SBJDeclarationPath = [.property("ingredientBatches")]
		let batches = try title(batchesPath, catalog: catalog)
		let namePath = batchesPath + [.member, .member, .property("name")]
		let name = try title(namePath, catalog: catalog)
		let owners = try current.describe(.init(keys: [batches])).children
		#expect(owners.count == 2)
		let first = try #require(owners.first)
		let second = try #require(owners.last)
		#expect(try current.describe(.init(keys: [batches, first])).children == recipe.ingredientBatches[0].map(\.name))
		let empty = try current.describe(.init(keys: [batches, second]))
		#expect(empty.children.isEmpty && empty.complete)
		let carrot = recipe.ingredientBatches[0][0].name
		let target = try current.locate(.init(keys: [batches, first, carrot, name]))
		#expect(target.declaration.path == namePath)
		#expect(target.occurrence?.members.filter { $0.declarationPath.last == .member }.count == 2)
		#expect(target.occurrence?.value as? String == carrot)
		#expect(throws: SBJPathFailure.Reason.invalidPath) {
			try current.locate(.init(keys: [batches, second, carrot, name]))
		}
	}

	@Test func optionalWrappersAreTransparentButAbsentBranchesAreNotSubstituted() throws {
		let recipe = SBJStructureSampleModel()
		let current = navigation(recipe)
		let presentPath: SBJDeclarationPath = [.property("garnish")]
		let present = try title(presentPath, catalog: catalog)
		let namePath = presentPath + [.optionalMember, .property("name")]
		let name = try title(namePath, catalog: catalog)
		#expect(try current.locate(.init(keys: [present])).declaration.path == presentPath)
		#expect(try current.describe(.init(keys: [present])).children.contains(name))
		#expect(try current.locate(.init(keys: [present, name])).occurrence?.value as? String == recipe.garnish?.name)
		let absent = try title([.property("optionalGarnish")], catalog: catalog)
		let description = try current.describe(.init(keys: [absent]))
		#expect(description.children.isEmpty && description.complete)
		#expect(throws: SBJPathFailure.Reason.runtimeState(.unset)) {
			try current.locate(.init(keys: [absent, name]))
		}
		let atomic = try title([.property("panDepth")], catalog: catalog)
		let leaf = try current.describe(.init(keys: [atomic]))
		#expect(leaf.hasValue && leaf.hasChildren && leaf.complete)
		#expect(!leaf.children.isEmpty)
		let empty = try title([.property("optionalIngredientBatch")], catalog: catalog)
		#expect(try current.describe(.init(keys: [empty])).children.isEmpty)
		#expect(throws: SBJPathFailure.Reason.invalidPath) {
			try current.locate(.init(keys: [empty, "[0]"]))
		}
		let absentBatch = try title([.property("absentIngredientBatch")], catalog: catalog)
		#expect(throws: SBJPathFailure.Reason.runtimeState(.unset)) {
			try current.locate(.init(keys: [absentBatch, "[0]"]))
		}
	}

	@Test func enumCasesOwnTheirPayloadAndInactiveCasesDoNotResolve() throws {
		let current = navigation(SBJStructureSampleModel())
		let instructionPath: SBJDeclarationPath = [.property("ovenInstruction")]
		let instruction = try title(instructionPath, catalog: catalog)
		let declaration = try #require(catalog.declarations.first { $0.path == instructionPath })
		let oven = try #require(declaration.cases.first { $0.sourceName == "oven" }).primaryName
		let adjust = try #require(declaration.cases.first { $0.sourceName == "adjustTemperature" }).primaryName
		let payload = try #require(catalog.declarations.first {
			$0.path == instructionPath + [.enumPayload(caseName: "oven", name: "Explanation")]
		})
		let description = try current.describe(.init(keys: [instruction]))
		#expect(description.children == [oven])
		let casePath = SBJResolvedKeyPath(keys: [instruction, oven])
		#expect(try current.locate(casePath).enumCase?.sourceName == "oven")
		#expect(try current.describe(casePath).children.contains(payload.primaryName))
		let target = try current.locate(.init(keys: [instruction, oven, payload.primaryName]))
		#expect(target.declaration.path == payload.path)
		#expect(target.occurrence?.value as? String == "Roast until browned\nTurn halfway")
		#expect(throws: SBJPathFailure.Reason.runtimeState(.inactive)) {
			try current.locate(.init(keys: [instruction, adjust]))
		}
		#expect(throws: SBJPathFailure.Reason.invalidPath) {
			try current.locate(.init(keys: [instruction, payload.primaryName]))
		}
		// Type-only navigation can describe the declarations of every case.
		let staticNavigation = SBJPathNavigation(catalog: catalog, source: .declarations, limit: 10_000)
		#expect(Set(try staticNavigation.describe(.init(keys: [instruction])).children) == Set(declaration.cases.map(\.primaryName)))
		#expect(try staticNavigation.locate(.init(keys: [instruction, adjust])).enumCase?.sourceName == "adjustTemperature")
		let optionalPath: SBJDeclarationPath = [.property("optionalCookingInstruction")]
		let optional = try title(optionalPath, catalog: catalog)
		#expect(try current.describe(.init(keys: [optional])).children == [adjust])
		#expect(try current.locate(.init(keys: [optional, adjust])).enumCase?.sourceName == "adjustTemperature")
	}

	@Test func incompleteEnumerationCannotEstablishAnExactAddress() throws {
		let limitedCatalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 1)
		let staticNavigation = SBJPathNavigation(catalog: limitedCatalog, source: .declarations, limit: 10_000)
		let nutrition = try title([.property("nutrition")], catalog: limitedCatalog)
		let calories = try title([.property("nutrition"), .property("caloriesPerServing")], catalog: catalog)
		#expect(!(try staticNavigation.describe(.init(keys: [nutrition])).complete))
		#expect(throws: SBJPathFailure.Reason.resourceLimit) {
			try staticNavigation.locate(.init(keys: [nutrition, calories]))
		}
		var recipe = SBJStructureSampleModel()
		let rootCount = catalog.declarations.filter { $0.path.count == 1 }.count
		recipe.ingredientBatches = Array(repeating: [], count: rootCount + 1)
		let limited = SBJPathNavigation(catalog: catalog, source: .snapshot(recipe), limit: rootCount)
		let batches = try title([.property("ingredientBatches")], catalog: catalog)
		let truncated = try limited.describe(.init(keys: [batches]))
		#expect(!truncated.complete)
		#expect(truncated.children.count == rootCount)
		let disclosed = try #require(truncated.children.first)
		#expect(throws: SBJPathFailure.Reason.resourceLimit) {
			try limited.locate(.init(keys: [batches, disclosed]))
		}
		let wrongType = SBJPathNavigation(catalog: catalog, source: .snapshot("wrong root"), limit: 10_000)
		#expect(throws: SBJPathFailure.Reason.unavailable) { try wrongType.locate(.init(keys: [])) }
	}
}
#endif
