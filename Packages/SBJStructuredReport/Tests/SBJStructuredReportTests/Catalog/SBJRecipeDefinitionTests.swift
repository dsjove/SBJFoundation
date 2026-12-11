#if DEBUG
import Testing
import SBJStructure
@testable import SBJStructuredReport

struct SBJRecipeDefinitionTests {
    @Test func recipeMethodContractsSurviveSorting() throws {
        let catalog = SBJDefinitionCatalog(SBJStructureSampleModel.self)
        for current in [catalog, catalog.sorted(using: .init(propertySort: .alphabetical))] {
            let root = try #require(current.types.first { $0.swiftType == SBJStructureSampleModel.self })
            let scale = try #require(root.methods.first { $0.sourceName == "scaleRecipe" })
            #expect(scale.effect == .documentMutation)
            #expect(scale.isMutating)
            #expect(scale.isThrowing)
            #expect(scale.parameters.first?.label == "toServings")
            #expect(ObjectIdentifier(scale.returnType) == ObjectIdentifier(Int.self))
            let projection = try #require(root.methods.first { $0.sourceName == "projectedPreparationMinutes" })
            #expect(projection.effect == .calculation)
            #expect(projection.parameters.last?.defaultExpression == "false")
            #expect(root.methods.contains { $0.sourceName == "projectedCookingTime" })
            let instruction = try #require(current.types.first { $0.swiftType == SBJStructureSampleCookingInstruction.self })
            #expect(instruction.methods.contains { $0.sourceName == "isOvenInstruction" && $0.effect == .calculation })
        }
    }

    @Test func recipeComputedFieldsRetainAccessAndConstraints() throws {
        let catalog = SBJDefinitionCatalog(SBJStructureSampleModel.self)
        let root = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleModel.self })
        guard case .structure(let fields) = root.content else { Issue.record("Expected recipe structure"); return }
        let total = try #require(fields.first { $0.swiftIdentifier == "totalMinutes" })
        #expect(total.isComputed)
        #expect(total.access == .readWrite)
        #expect(!total.constraints.isEmpty)
        #expect(total.visibility == .publicAccess)
        let calories = try #require(fields.first { $0.swiftIdentifier == "totalCalories" })
        #expect(calories.isComputed)
        #expect(calories.access == .readOnly)
    }

    @Test func methodVisibilityRespectsCatalogOptions() throws {
        let options: SBJTraversalOptions = [.stored, .computed, .readWrite, .readOnly, .internalAccess]
        let root = try #require(SBJDefinitionCatalog(SBJStructureSampleModel.self, traversalOptions: options).types.first { $0.swiftType == SBJStructureSampleModel.self })
        #expect(root.methods.isEmpty)
    }
}
#endif
