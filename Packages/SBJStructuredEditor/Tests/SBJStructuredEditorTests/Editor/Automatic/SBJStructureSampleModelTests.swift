#if DEBUG && !os(tvOS) && !os(watchOS)
import Testing
import SwiftUI
import SBJStructure
@testable import SBJStructuredEditor

/// Editor-owned contract: the canonical DataDefinition recipe is rendered by
/// the structural projection, rather than by generated editor macros.
struct SBJRecipeEditorProjectionTests {
		@MainActor
		@Test func recipeFieldsUseGeneratedPresentationMetadata() {
				let fields = SBJStructuralFieldProjection.fields(of: SBJStructureSampleModel.self)
				let names = fields.map(\.name)
				#expect(names.contains("Name"))
				#expect(names.contains("Editor Display Name"))
				#expect(!names.contains("Editor Int8"))
				#expect(!names.contains("Editor UInt64"))
				#expect(!names.contains("Editor Date"))
		}

		@MainActor
		@Test func recipeAssociatedEnumsAreProjectedThroughDefinitionCases() {
				let cases = SBJStructureSampleCookingInstruction.sbjAssociatedCases
				#expect(cases.map(\.sourceName) == ["adjustTemperature", "oven", "rest", "substitutions"])
				let recipe = SBJStructureSampleModel()
				#expect(recipe.noCookingInstruction == nil)
				#expect(recipe.cookingInstructionArray.count == 2)
				#expect(recipe.cookingStages.count == 2)
		}
		@MainActor
		@Test func computedScheduleChangesAreVisibleInChangedFilter() throws {
				let original = SBJStructureSampleModel()
				var recipe = original
				recipe.totalMinutes = -5
				let fields = SBJStructuralFieldProjection.fields(of: SBJStructureSampleModel.self, traversalOptions: .all)
				let criteria = SBJStructuralSearchCriteria(showChangedOnly: true)
				let actual = Set(fields.filter {
						$0.isIncluded(root: recipe, originalRoot: original, registry: .init(), criteria: criteria, traversalOptions: .all)
				}.map { $0.metadata.sourceName })
				let differences = SBJStructuralDifferences.between(original, recipe, options: .all)
				let expected: Set<String> = ["preparationMinutes", "cookingMinutes", "totalMinutes"]
				#expect(expected.isSubset(of: actual))
				#expect(expected.allSatisfy { name in differences.contains { $0.identityPath == ["property:" + name] } })
				#expect(!actual.contains("name"))
				#expect(recipe.totalMinutes == 0)
		}

	@MainActor
	@Test func invariantDiagnosticsAreASeparateSessionPolicy() {
		var recipe = SBJStructureSampleModel()
		recipe.servings = 0
		let direct = SBJEditorDiagnostics.issues(for: recipe, registry: .init(),
			traversalOptions: .all, includesInvariantValidation: true)
		let prospective = SBJEditorDiagnostics.issues(for: recipe, registry: .init(),
			traversalOptions: .all, includesInvariantValidation: false)
		#expect(direct.contains { $0.kind == .validation })
		#expect(!prospective.contains { $0.kind == .validation })
		#expect(prospective == direct.filter { $0.kind != .validation })
	}

		@MainActor
		@Test func recipeBaselineIsStableAcrossEdits() throws {
				var recipe = SBJStructureSampleModel()
				let baseline = SBJEditorBaseline(documentID: "recipe", value: recipe, isolation: .valueSemantic)
				recipe.totalMinutes = 10
				#expect(try baseline.result.get().totalMinutes == 55)
				#expect(recipe.totalMinutes == 10)
				let replacement = SBJEditorBaseline(documentID: "other", value: recipe, isolation: .valueSemantic)
				#expect(try replacement.result.get().totalMinutes == 10)
		}

		@MainActor
		@Test func referenceBaselineRequiresIndependentCopy() throws {
				final class Stock { var quantity = 5 }
				let stock = Stock()
				let invalid = SBJEditorBaseline(documentID: nil, value: stock, isolation: .valueSemantic)
				#expect(throws: SBJStructuralIsolationError.sharedReferenceRoot) { try invalid.result.get() }
				let isolation = SBJStructuralIsolation<Stock> { source in
						let copy = Stock()
						copy.quantity = source.quantity
						return copy
				}
				let baseline = SBJEditorBaseline(documentID: nil, value: stock, isolation: isolation)
				stock.quantity = 2
				#expect(try baseline.result.get().quantity == 5)
		}
		@MainActor
		@Test func ingredientActionsFollowIdentityAfterReordering() throws {
				var recipe = SBJStructureSampleModel()
				let entries = SBJCollectionTraversal.array(recipe.ingredients,
						itemTitleKey: \SBJStructureSampleIngredient.name,
						identityKeyPath: \SBJStructureSampleIngredient.id)
				let entry = try #require(entries.dropFirst().first)
				let targetID = entry.value.id
				let binding = Binding(get: { recipe.ingredients }, set: { recipe.ingredients = $0 })
				let actions = SBJArrayElementActions.make(parent: binding, index: 1, count: entries.count,
						canReorder: true, resolvedIndex: {
								SBJCollectionTraversal.currentIndex(of: entry, in: recipe.ingredients,
										identityKeyPath: \SBJStructureSampleIngredient.id)
						})
				recipe.ingredients.swapAt(1, 3)
				actions.remove?()
				#expect(!recipe.ingredients.contains { $0.id == targetID })
				let remaining = recipe.ingredients.map(\.id)
				actions.remove?()
				#expect(recipe.ingredients.map(\.id) == remaining)
		}
}
#endif
