#if DEBUG
import Foundation
import Testing
@testable import SBJStructure

struct SBJRecipeIsolationTests {
    private func location(_ name: String) throws -> [String] {
        let ordinal = try #require(SBJStructureSampleModel.sbjProperties.firstIndex { $0.sourceName == name })
        return ["field:\(ordinal)"]
    }

    @Test func computedScheduleReportsActualClampedResult() throws {
        let recipe = SBJStructureSampleModel()
        let result = try SBJStructuralMutation.replacingIsolated(
            recipe, at: location("totalMinutes")[...], with: -5,
            isolation: .valueSemantic, options: .all)
        #expect(recipe.totalMinutes == 55)
        #expect(result.candidate.totalMinutes == 0)
        #expect(result.candidate.preparationMinutes == 0)
        #expect(result.candidate.cookingMinutes == 0)
        let changes = Dictionary(uniqueKeysWithValues: result.differences.map { ($0.identityPath, $0) })
        #expect(Set(changes.keys) == Set([["property:preparationMinutes"], ["property:cookingMinutes"], ["property:totalMinutes"]]))
        #expect(changes[["property:totalMinutes"]]?.after?.value as? Int == 0)
        #expect(changes[["property:totalMinutes"]]?.before?.value as? Int == 55)
    }

    @Test func unchangedAndInvalidReplacementsAreNotChanges() throws {
        let recipe = SBJStructureSampleModel()
        let unchanged = try SBJStructuralMutation.replacingIsolated(
            recipe, at: location("totalMinutes")[...], with: 55,
            isolation: .valueSemantic, options: .all)
        #expect(unchanged.differences.isEmpty)
        #expect(throws: SBJValidationError.self) {
            try SBJStructuralMutation.replacingIsolated(
                recipe, at: location("servings")[...], with: 0,
                isolation: .valueSemantic, options: .all)
        }
        #expect(recipe.servings == 4)
    }

    @Test func scalingReportsIngredientAndDerivedNutritionChanges() throws {
        let recipe = SBJStructureSampleModel()
        let method = try #require(SBJStructureSampleModel.sbjMethods.first { $0.definition.sourceName == "scaleRecipe" })
        #expect(method.definition.effect == .documentMutation)
        let result = try method.invokingIsolated(on: recipe, arguments: [8], isolation: .valueSemantic)
        let differences = SBJStructuralDifferences.between(recipe, result.receiver, options: .all)
        #expect(recipe.servings == 4)
        #expect(result.receiver.servings == 8)
        #expect(result.receiver.totalCalories == 3_360)
        #expect(differences.contains { $0.identityPath == ["property:totalCalories"] && $0.after?.isWritableProperty == false })
        #expect(differences.filter { $0.identityPath.first == "property:ingredients" && $0.identityPath.last == "property:quantity" }.count == 5)
    }

    @Test func collectionOrderAndOptionalPresenceAreReported() {
        let recipe = SBJStructureSampleModel()
        var changed = recipe
        changed.ingredients.swapAt(0, 1)
        changed.garnish = nil
        let differences = SBJStructuralDifferences.between(recipe, changed, options: .all)
        #expect(Set(differences.map(\.identityPath)) == Set([["property:ingredients"], ["property:garnish"]]))
    }

    @Test func pureCalculationLeavesRecipeUnchanged() throws {
        let recipe = SBJStructureSampleModel()
        let method = try #require(SBJStructureSampleModel.sbjMethods.first { $0.definition.sourceName == "projectedPreparationMinutes" })
        #expect(method.definition.effect == .calculation)
        let result = try method.invokingIsolated(on: recipe, arguments: [3, false], isolation: .valueSemantic)
        #expect(result.value as? Int == 60)
        #expect(SBJStructuralDifferences.between(recipe, result.receiver, options: .all).isEmpty)
    }

    @Test func isolatedNestedMethodUsesExactMemberAndReportsItsResult() throws {
        let recipe = SBJStructureSampleModel()
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
        let owner: [SBJStructuralSemanticStep] = [.property("pantryByID"), .member, .dictionaryValue]
        let method = try #require(catalog.methods(at: owner).first { $0.definition.sourceName == "scaleQuantity" })
        let result = try catalog.invokingIsolated(method: method, in: recipe, arguments: [Decimal(3)],
            isolation: .valueSemantic, options: .all) { $0.dictionaryKey as? String == "stock-002" }
        #expect(recipe.pantryByID["stock-002"]?.quantity == 2)
        #expect(result.receiver.pantryByID["stock-002"]?.quantity == 6)
        #expect(result.receiver.pantryByID["stock-001"]?.quantity == 1)
        #expect(result.differences.count == 1)
        #expect(result.differences.first?.identityPath.first == "property:pantryByID")
        #expect(result.differences.first?.identityPath.last == "property:quantity")
    }

    @Test func atomicAndAssociatedEnumRootsAreComparable() {
        let volume = UnitValue<VolumeUnit>(1, unit: .cup)
        let larger = UnitValue<VolumeUnit>(2, unit: .cup)
        #expect(SBJStructuralDifferences.between(volume, larger, options: .all).count == 1)
        let before = SBJStructureSampleCookingMethod.automatic
        let after = SBJStructureSampleCookingMethod.configured(.init())
        #expect(SBJStructuralDifferences.between(before, after, options: .all).first?.kind == .changed)
    }

    @Test func referenceMembersRequireExplicitDetachment() throws {
        // A small reference-specific fixture, not a competing application model.
        final class PantryStock {
            var quantity: Int
            init(_ quantity: Int) { self.quantity = quantity }
        }
        struct Pantry { var stock: PantryStock }
        let original = Pantry(stock: PantryStock(5))
        let isolation = SBJStructuralIsolation<Pantry> { Pantry(stock: PantryStock($0.stock.quantity)) }
        let candidate = try isolation.snapshot(of: original)
        candidate.stock.quantity = 1
        #expect(original.stock.quantity == 5)
        #expect(candidate.stock !== original.stock)
    }
}
#endif
