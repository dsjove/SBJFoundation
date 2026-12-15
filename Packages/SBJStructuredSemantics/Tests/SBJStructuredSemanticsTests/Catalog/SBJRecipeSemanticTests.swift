#if DEBUG
import Foundation
import Testing
import SBJLocalization
import SBJStructure
@testable import SBJStructuredSemantics

struct SBJRecipeSemanticTests {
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

    @Test func methodCatalogResolvesLiveMembersWithoutInventingPropertyPaths() throws {
        let original = SBJStructureSampleModel()
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
        let owner: [SBJStructuralSemanticStep] = [.property("pantryByID"), .member, .dictionaryValue]
        let method = try #require(catalog.methods(at: owner).first { $0.definition.sourceName == "scaleQuantity" })
        #expect(method.vocabulary.contains("adjust quantity"))
        #expect(method.isReceiverWritable)
        #expect(catalog.declarations.allSatisfy { $0.sourceName != "scaleQuantity" })
        #expect(throws: SBJMethodInvocationError.ambiguousReceiver) {
            try catalog.invoking(method: method, in: original, arguments: [Decimal(3)]) { $0.semanticKey == "Olive oil" }
        }
        let changed = try catalog.invoking(method: method, in: original, arguments: [Decimal(3)]) { $0.dictionaryKey as? String == "stock-002" }
        #expect(changed.receiver.pantryByID["stock-002"]?.quantity == 6)
        #expect(changed.receiver.pantryByID["stock-001"]?.quantity == 1)
        #expect(original.pantryByID["stock-002"]?.quantity == 2)
        let absentOwner: [SBJStructuralSemanticStep] = [.property("optionalGarnish"), .optionalMember]
        let absent = try #require(catalog.methods(at: absentOwner).first { $0.definition.sourceName == "scaleQuantity" })
        #expect(throws: SBJMethodInvocationError.missingReceiver) {
            try catalog.invoking(method: absent, in: original, arguments: [Decimal(2)])
        }
    }
}

extension SBJRecipeSemanticTests {
  @Test func semanticCollectionSample() {
    let recipe = SBJStructureSampleModel()
    let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
    let garnish: [SBJStructuralSemanticStep] = [.property("garnish")]
    #expect(catalog.declaration(at: garnish)?.primaryName == "Finishing ingredient")
    #expect(catalog.declaration(at: garnish)?.primaryName == SBJStructureSampleModel.propertyMetadata(for: \.garnish)?.primaryName)
    #expect(catalog.declaration(at: [.property("preparationMinutes")])?.primaryName == SBJStructureSampleModel.propertyMetadata(for: \.preparationMinutes)?.primaryName)
    #expect(catalog.declaration(at: garnish)?.aliases.contains("Topping") == true)
    #expect(catalog.resolve(in: recipe, path: garnish + [.optionalMember]) { $0.semanticKey == "Parsley" }.occurrences.count == 1)
    #expect(catalog.resolve(in: recipe, path: [.property("pantryByID"), .member, .dictionaryValue]) { $0.semanticKey == "Olive oil" }.occurrences.count == 2)
    #expect(catalog.resolve(in: recipe, path: [.property("pantryByKey"), .member, .dictionaryValue]).occurrences.first?.members.last?.semanticKey == "reserve")
    #expect(catalog.resolve(in: recipe, path: [.property("garnishChoices"), .member]) { $0.semanticKey == "Parsley" }.occurrences.count == 2)
    #expect(catalog.resolve(in: recipe, path: [.property("ingredientBatches"), .member]).occurrences.compactMap(\.collectionCount) == [2, 0])
    #expect(catalog.resolve(in: recipe, path: [.property("optionalIngredientBatch"), .optionalMember]).occurrences.first?.collectionCount == 0)
    #expect(catalog.resolve(in: recipe, path: [.property("absentIngredientBatch")]).occurrences.first?.collectionCount == 0)
  }
}

#endif
