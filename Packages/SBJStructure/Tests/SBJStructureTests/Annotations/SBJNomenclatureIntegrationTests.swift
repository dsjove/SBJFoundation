import Testing
import SBJLocalization
@testable import SBJStructure

#if DEBUG
@Test func recipePropertyNomenclatureMergesEachAttribute() throws {
    let shared = SBJStructureSampleCourse.nomenclature
    let info = try #require(SBJStructureSampleModel.propertyNomenclature(for: \.course))
    #expect(info.title == shared.title)
    #expect(info.summary == SBJStructureSampleModel.courseNomenclature.summary)
    #expect(info.summary != shared.summary)
    #expect(info.details == shared.details)
    #expect(info.accessibilityHint == shared.accessibilityHint)
    #expect(info.semanticType == shared.semanticType)
    #expect(SBJStructureSampleModel.propertyNomenclature(for: \.name) == nil)
}

@Test func recipeOptionalCourseInheritsAllTypeDefaults() throws {
    let shared = SBJStructureSampleCourse.nomenclature
    let info = try #require(SBJStructureSampleModel.propertyNomenclature(for: \.optionalCourse))
    #expect(info.title == shared.title)
    #expect(info.summary == shared.summary)
    #expect(info.details == shared.details)
    #expect(info.accessibilityHint == shared.accessibilityHint)
    #expect(info.semanticType == shared.semanticType)
}

@Test func recipeNomenclatureResolutionPreservesExplicitAttributes() throws {
    let shared = SBJStructureSampleCourse.nomenclature
    let override = SBJNomenclature(
        title: "Specific title", semanticType: "Specific course", details: "Specific details",
        accessibilityLabel: "Specific accessibility label"
    )
    let resolved = override.mergingDefaults(from: shared)
    #expect(resolved.title == override.title)
    #expect(resolved.semanticType == override.semanticType)
    #expect(resolved.summary == shared.summary)
    #expect(resolved.details == override.details)
    #expect(resolved.accessibilityLabel == override.accessibilityLabel)
    #expect(resolved.accessibilityHint == shared.accessibilityHint)
    #expect(override.summary == nil)
    let effective = try #require(SBJNomenclatureResolver.resolve(override, for: SBJStructureSampleCourse.self))
    #expect(effective.summary == shared.summary)
    #expect(effective.semanticType == override.semanticType)
}

@Test func structuralTypesProvideSemanticTypeDefaultsThroughGeneratedConformances() throws {
    #expect(SBJNomenclatureResolver.resolve(nil, for: SBJStructureSampleModel.self)?.semanticType == "SBJ Structure Sample Model")
    let methodType = try #require(SBJNomenclatureResolver.resolve(nil, for: SBJStructureSampleCookingMethod.self))
    #expect(methodType.semanticType == "SBJ Structure Sample Cooking Method")
    let declared = SBJStructureSampleModel.cookingMethodNomenclature
    #expect(declared.semanticType == "Cooking Approach")
    #expect(declared.title == "Cooking Method")
    let lookup = try #require(SBJStructureSampleModel.propertyNomenclature(for: \.cookingMethod))
    #expect(lookup.semanticType == declared.semanticType)
    let metadata = try #require(SBJStructureSampleModel.propertyMetadata(for: \.cookingMethod))
    #expect(metadata.info?.semanticType == declared.semanticType)
    #expect(metadata.primaryName == declared.title)
    #expect(metadata.info?.semanticType != methodType.semanticType)
    #expect(SBJStructureSampleModel.propertyMetadata(for: \.course)?.primaryName == "Course")
}

@Test func generatedCollectionMetadataInheritsOwnedMeaningWithoutReplacingPropertyNames() throws {
    let expected = try #require(SBJNomenclatureResolver.resolve(nil, for: SBJStructureSampleIngredient.self)?.semanticType)
    #expect(expected == "SBJ Structure Sample Ingredient")
    let metadata = SBJStructureSampleModel.sbjProperties
    for sourceName in ["ingredients", "pantryByID", "garnishChoices", "optionalGarnish", "ingredientBatches", "optionalIngredientBatch"] {
        let property = try #require(metadata.first { $0.sourceName == sourceName })
        #expect(property.info?.semanticType == expected)
        #expect(property.primaryName == sourceName.uncamelCased)
    }
    let garnish = try #require(SBJStructureSampleModel.propertyMetadata(for: \.garnish))
    #expect(garnish.info?.semanticType == expected)
    #expect(garnish.primaryName == "Finishing ingredient")
    #expect(garnish.aliases.contains("Topping"))
    let course = try #require(SBJStructureSampleModel.propertyMetadata(for: \.course))
    #expect(course.info?.semanticType == "Meal Course")
    #expect(course.primaryName == "Course")
    #expect(SBJStructureSampleModel.propertyMetadata(for: \.optionalCourse)?.info?.semanticType == "Meal Course")
}
#endif


@Test func definitionTypeInfoResolutionDoesNotInventDefaultsForUnannotatedTypes() {
    let original = SBJNomenclature(title: "Count")
    let resolved = SBJNomenclatureResolver.resolve(original, for: Int.self)
    #expect(resolved?.title == "Count")
    #expect(resolved?.summary == nil)
    #expect(SBJNomenclatureResolver.resolve(nil, for: String.self) == nil)
}

@Test func nomenclatureDetailsMergeWithDefaults() {
    let defaults = SBJNomenclature(details: "Default instructions")
    let explicit = SBJNomenclature(title: "Title")
    #expect(explicit.mergingDefaults(from: defaults).details == defaults.details)
    let override = SBJNomenclature(details: "Override")
    #expect(override.mergingDefaults(from: defaults).details == override.details)
}
