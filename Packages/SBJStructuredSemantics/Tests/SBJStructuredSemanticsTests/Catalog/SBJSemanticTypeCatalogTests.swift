#if DEBUG
import SBJLocalization
import SBJStructure
import Testing
@testable import SBJStructuredSemantics

struct SBJSemanticTypeCatalogTests {
    @Test func typeMeaningPropagatesWithoutChangingPropertyOrMemberAddresses() throws {
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
        let ingredients = try #require(catalog.declaration(at: [.property("ingredients")]))
        let element = try #require(catalog.declaration(at: [.property("ingredients"), .member]))
        let declaredProperty = try #require(SBJStructureSampleModel.propertyMetadata(for: \.ingredients))
        #expect(ingredients.primaryName == declaredProperty.primaryName)
        #expect(ingredients.nomenclature?.semanticType == element.nomenclature?.semanticType)
        #expect(ingredients.nomenclature?.semanticType == "SBJ Structure Sample Ingredient")
        let recipe = SBJStructureSampleModel()
        let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(recipe), limit: 10_000)
        let path = SBJResolvedKeyPath(keys: [ingredients.primaryName, recipe.ingredients[0].name])
        let meaning = try navigation.describe(path)
        #expect(meaning.nomenclature.title == recipe.ingredients[0].name)
        #expect(meaning.nomenclature.semanticType == element.nomenclature?.semanticType)
        #expect(try navigation.locate(path).occurrence?.members.last?.title == recipe.ingredients[0].name)
    }
}
#endif
