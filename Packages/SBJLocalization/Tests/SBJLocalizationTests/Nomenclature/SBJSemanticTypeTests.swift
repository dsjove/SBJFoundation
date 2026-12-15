import Testing
@testable import SBJLocalization

private struct DomainIngredient: SBJNomenclatureProviding {
    static let nomenclature = SBJNomenclature(title: "Ingredient", summary: "Food", details: "Preparation", aliases: ["component"], accessibilityLabel: "Ingredient")
}
private struct DomainLength: SBJNomenclatureProviding {
    static let nomenclature = SBJNomenclature(semanticType: "Length")
}
private struct DomainDefault<Value>: SBJNomenclatureProviding {}

struct SBJSemanticTypeTests {
    @Test func explicitPropertyThenTypeThenGeneratedMeaning() throws {
        let generated = try #require(SBJNomenclatureResolver.resolve(nil, for: DomainIngredient.self))
        #expect(generated.semanticType == "Domain Ingredient")
        #expect(generated.title == "Ingredient")
        #expect(DomainIngredient.nomenclature.semanticType == nil)
        let override = SBJNomenclatureResolver.resolve(.init(title: "Garnish", semanticType: "Finishing ingredient"), for: DomainIngredient.self)
        #expect(override?.semanticType == "Finishing ingredient")
        #expect(override?.title == "Garnish")
        #expect(override?.summary == "Food")
        #expect(SBJNomenclatureResolver.resolve(nil, for: DomainLength.self)?.semanticType == "Length")
        #expect(SBJNomenclatureResolver.resolve(nil, for: DomainDefault<Int>.self)?.semanticType == "Domain Default")
        #expect(SBJNomenclatureResolver.resolve(nil, for: Int.self) == nil)
    }

    @Test func ownershipInheritsMeaningNotContainerImplementationOrMemberTitle() {
        for type: Any.Type in [[DomainIngredient].self, [String: DomainIngredient].self, [DomainIngredient]?.self, [[DomainIngredient]].self] {
            let result = SBJNomenclatureResolver.resolve(.init(title: "Ingredients"), for: type)
            #expect(result?.semanticType == "Domain Ingredient")
            #expect(result?.title == "Ingredients")
            #expect(result?.summary == "Food")
            #expect(result?.accessibilityLabel == nil)
            #expect(SBJNomenclatureResolver.resolve(nil, for: type)?.nonEmptyTitle == nil)
        }
        #expect(SBJNomenclatureResolver.resolve(nil, for: DomainIngredient?.self)?.title == "Ingredient")
        #expect(SBJNomenclatureResolver.resolve(nil, for: DomainIngredient?.self)?.semanticType == "Domain Ingredient")
        #expect(SBJNomenclatureResolver.resolve(nil, for: Set<DomainHashable>.self)?.semanticType == "Domain Hashable")
        #expect(SBJNomenclatureResolver.resolve(nil, for: [Int].self) == nil)
    }

    @Test func nestedNomenclatureMergesSemanticTypeIndependentlyOfTitle() {
        let type = SBJNomenclature(children: ["amount": .init(title: "Amount", semanticType: "Length")])
        let property = SBJNomenclature(children: ["amount": .init(title: "Height")])
        let merged = property.mergingDefaults(from: type)
        #expect(merged.children["amount"]?.semanticType == "Length")
        #expect(merged.children["amount"]?.title == "Height")
        #expect(property.children["amount"]?.semanticType == nil)
    }
}
private struct DomainHashable: Hashable, SBJNomenclatureProviding {}
