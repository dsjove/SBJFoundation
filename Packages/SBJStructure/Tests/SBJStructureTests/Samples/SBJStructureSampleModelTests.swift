#if DEBUG
import Testing
@testable import SBJStructure


struct SBJStructureSampleModelTests {
  @Test func canonicalSampleProvidesRepresentativeStructuralMetadata() {
    let servings = SBJStructureSampleModel.propertyMetadata(for: \SBJStructureSampleModel.servings)
    #expect(servings?.constraints == [.integerRules(SBJIntegerRules(range: 1...24))])

    let ingredients = SBJStructureSampleModel.propertyMetadata(
      for: \SBJStructureSampleModel.ingredients)
    #expect(ingredients?.kind == .array)
    #expect(ingredients?.hints.contains(.arrayPresentation(SBJArrayPresentationValue(reorderable: true))) == true)

    let sourceURL = SBJStructureSampleModel.propertyMetadata(
      for: \SBJStructureSampleModel.sourceURL)
    #expect(sourceURL?.kind == .optional)
  }

  @Test func sampleNomenclatureUsesCustomExtensionAndStructuralFallback() {
    #expect(SBJStructureSampleModel.propertyNomenclature(for: \SBJStructureSampleModel.preparationMinutes)
      == SBJStructureSampleModel.customPreparationMetadata)
    #expect(SBJStructureSampleModel.propertyNomenclature(for: \SBJStructureSampleModel.servings)
      == SBJStructureSampleModel.servingsNomenclature)
    #expect(SBJStructureSampleModel.propertyNomenclature(for: \SBJStructureSampleModel.lastMade)
      == SBJStructureSampleModel.lastMadeNomenclature)
    #expect(SBJStructureSampleModel.propertyNomenclature(for: \SBJStructureSampleModel.name)
      == SBJStructureSampleModel._nomenclature(for: \SBJStructureSampleModel.name))
  }


  @Test func extensionNomenclatureFlowsIntoStructuralMetadata() {
    let servings = SBJStructureSampleModel.propertyMetadata(for: \SBJStructureSampleModel.servings)
    #expect(servings?.info == SBJStructureSampleModel.servingsNomenclature)
    let preparation = SBJStructureSampleModel.propertyMetadata(for: \SBJStructureSampleModel.preparationMinutes)
    #expect(preparation?.info == SBJStructureSampleModel.customPreparationMetadata)
  }

  @Test func enumExtensionNomenclatureUsesCaseNames() {
    #expect(SBJStructureSampleCookingInstruction.sbjCaseNomenclature(for: "oven")
      == SBJStructureSampleCookingInstruction.ovenNomenclature)
    #expect(SBJStructureSampleCookingInstruction.sbjCaseNomenclature(for: "missing") == nil)
  }

  @Test func canonicalSampleExercisesValidationAndStructuralComparison() {
    let original = SBJStructureSampleModel()
    var changed = original
    changed.servings = 0

    #expect(!original.sbjStructuralEquals(changed))
    #expect(throws: SBJValidationError.self) {
      try changed.invariant(at: \SBJStructureSampleModel.self)
    }
  }

  @Test func canonicalSampleExercisesSwiftSourceExport() {
    let source = SBJSwiftEncoder().encode(SBJStructureSampleModel(), named: "sample")
    #expect(source.contains("sample"))
    #expect(source.contains("Roasted Vegetable Pasta"))
    #expect(source.contains("var value = SBJStructureSampleModel()"))
    #expect(source.contains("value.name ="))
    #expect(source.contains("return value"))
    #expect(!source.contains("JSONDecoder"))
    #expect(!source.contains("Unsupported Swift source type"))
  }
}

/// Compile-time integration guards: generic constraints fail when the recipe
/// stops generating mutable structure / enum metadata.
struct SBJRecipeCompileTimeContractTests {
  private func acceptsMutableStructure<T: SBJMutableStructure>(_ type: T.Type) {}
  private func acceptsStructuredEnum<T: SBJStructuredEnum>(_ type: T.Type) {}

  @Test func recipeTypesCompileWithGeneratedStructureContracts() {
    acceptsMutableStructure(SBJStructureSampleModel.self)
    acceptsMutableStructure(SBJStructureSampleNutrition.self)
    acceptsMutableStructure(SBJStructureSampleIngredient.self)
    acceptsMutableStructure(SBJStructureSampleStep.self)
    acceptsMutableStructure(SBJStructureSampleCookingStage.self)
    acceptsStructuredEnum(SBJStructureSampleCookingInstruction.self)
    acceptsStructuredEnum(SBJStructureSampleCookingPlan.self)
    acceptsStructuredEnum(SBJStructureSampleHeatSetting.self)
  }

  @Test func recipeCasesCoverNoUnlabeledLabeledOptionalAndCollections() {
    let cases = SBJStructureSampleCookingInstruction.sbjAssociatedCases
    #expect(cases.count == 4)
    let recipe = SBJStructureSampleModel()
    #expect(recipe.cookingInstructionArray.count == 2)
    #expect(recipe.noCookingInstruction == nil)
    #expect(recipe.cookingStages.count == 2)
  }
}

@Test func sampleDurationAnnotations() {
    let elapsed = SBJStructureSampleModel.propertyMetadata(for: \.elapsedTime)
    let resting = SBJStructureSampleModel.propertyMetadata(for: \.restingTime)
    #expect(elapsed?.constraints.contains(.durationRules(.init(units: .milliseconds ... .day))) == true)
    #expect(resting?.constraints.contains(.durationRules(.init(units: .second ... .hour))) == true)
}

#endif
