#if DEBUG
  import CoreGraphics
  import Foundation
  import SBJLocalization

  /// Canonical recipe application shared by Structure, Editor, Report and AI.
  /// Recipes, cooking instructions, pantry inventory and card preferences.
  @SBJStructure
  public struct SBJStructureSampleModel: Codable {
    public init() {}

    public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
      switch method.sourceName {
      case "scaleRecipe": .documentMutation
      case "requestRecipePrint": .externalCommand
      case "projectedPreparationMinutes", "projectedCookingTime": .calculation
      default: .unspecified
      }
    }

    // MARK: - Recipe operations

    /// Preserve ingredient proportions when changing a recipe's serving count.
    public mutating func scaleRecipe(toServings count: Int) throws -> Int {
      guard (1...24).contains(count), (1...24).contains(servings) else {
        throw SBJStructureSampleOperationError.invalidServings
      }
      let factor = Decimal(count) / Decimal(servings)
      var scaled = ingredients
      for index in scaled.indices { try scaled[index].scaleQuantity(by: factor) }
      ingredients = scaled
      servings = count
      return servings
    }

    /// A parameterized, non-mutating calculation, not another stored property.
    public func projectedPreparationMinutes(forBatches batches: Int, overlap: Bool = false) -> Int?
    {
      guard batches > 0 else { return nil }
      if overlap { return preparationMinutes }
      let result = preparationMinutes.multipliedReportingOverflow(by: batches)
      return result.overflow ? nil : result.partialValue
    }

    /// Declares a sample external command. A host must dispatch it to its own
    /// transport and acknowledge the actual outcome. No printer is contacted
    /// by this sample declaration, and direct invocation fails closed.
    public func requestRecipePrint(copies: Int) throws -> String {
      throw NSError(domain: "SBJStructure.Sample.ExternalCommandRequiresHost", code: 1)
    }

    public static let requestRecipePrintNomenclature = SBJNomenclature(
      title: "Print recipe", summary: "Request printing the specified number of recipe copies through the host.")

    // MARK: - Recipe identity and timing

    @SBJString(minLength: 1, maxLength: 80)
    public var name = "Roasted Vegetable Pasta"

    @SBJString(minLength: 1, maxLength: 400)
    @SBJStringPresentation(.multiline)
    public var summary =
      "Roasted peppers, cauliflower, and onion tossed with pasta and a simple olive-oil dressing."

    @SBJInteger(range: 1...24)
    public var servings = 4

    @SBJInteger(range: 0...480)
    public var preparationMinutes = 20

    @SBJInteger(range: 0...720)
    public var cookingMinutes = 35

    public var course: SBJStructureSampleCourse = .dinner
    public var vegetarian = true
    public var rating = SBJStructureSampleRating(value: 4)

    // MARK: - Measurements and duration coverage

    @SBJUnitValue(min: 0, unitMutable: true)
    public var servingVolume = UnitValue<VolumeUnit>(1.5, unit: .cup)
    @SBJUnitValue(unitMutable: false)
    public var packageWeight = UnitValue<MassUnit>(340, unit: .gram)
    public var simmerTime = UnitValue<DurationUnit>(20, unit: .minute)

    // TimeInterval annotation coverage: fractional precision and whole-second
    // input both flow through the structured editor's duration text field.
    @SBJDuration(units: .milliseconds ... .day)
    public var elapsedTime: TimeInterval = 93.125

    @SBJDuration(units: .second ... .hour)
    public var restingTime: TimeInterval = 75
    public var panDepth: UnitValue<LengthUnit>? = .init(2, unit: .inch)

    // MARK: - Recipe provenance and card preferences

    @SBJDate(range: Date(timeIntervalSince1970: 0)...Date(timeIntervalSince1970: 4_102_444_800))
    public var lastMade: Date? = Date(timeIntervalSince1970: 1_700_000_000)

    @SBJOptional(required: true)
    @SBJURL(allowed: [.network])
    public var sourceURL: URL? = URL(string: "https://example.com/roasted-vegetable-pasta")

    @SBJData(min: 4, max: 16, modulo: 4)
    public var importFingerprint = Data([0x52, 0x43, 0x50, 0x45])

    @SBJColorPresentation(alpha: false)
    public var recipeCardTint = CodableColor(0.85, 0.35, 0.15, 1.0)

    public var recipeCardFontFamily: FontFamily? = nil
    public var recipeCardFont = CodableFont(nil, ofSize: 14)
    public var preferredVolumeSteps = UnitEditingPolicy<VolumeUnit>(defaultStep: 0.25)
    public var preferredMeasurementSystem: MeasurementSystem = .metric

    @SBJFieldPresentation(autoExpand: false)
    public var nutrition = SBJStructureSampleNutrition()
    public var heatSetting: SBJStructureSampleHeatSetting = .oven(celsius: 220, convection: true)

    // MARK: - Cooking instruction coverage
    // Alternate instruction shapes intentionally coexist to exercise enum cases,
    // independent bindings, optional presence and payload reconstruction.
    public var noCookingInstruction: SBJStructureSampleCookingInstruction? = nil
    public var temperatureAdjustment: SBJStructureSampleCookingInstruction = .adjustTemperature(-5)
    public var ovenInstruction: SBJStructureSampleCookingInstruction = .oven(
      temperature: 220, convection: true, explanation: "Roast until browned\nTurn halfway")
    public var restingInstruction: SBJStructureSampleCookingInstruction = .rest(
      start: Date(timeIntervalSince1970: 1_700_000_000),
      finish: Date(timeIntervalSince1970: 1_700_000_900), notes: nil)
    public var substitutionsInstruction: SBJStructureSampleCookingInstruction = .substitutions(
      quantities: [1, 2, 3],
      alternatives: ["pepper": "carrot", "pasta": "rice"],
      allergens: ["wheat", "nuts"])
    public var optionalCookingInstruction: SBJStructureSampleCookingInstruction? =
      .adjustTemperature(10)
    public var cookingInstructionArray: [SBJStructureSampleCookingInstruction] = [
      .adjustTemperature(3), .oven(temperature: 180, convection: false, explanation: "Gentle heat"),
    ]
    public var cookingInstructionDictionary: [String: SBJStructureSampleCookingInstruction] = [
      "vegetables": .adjustTemperature(5)
    ]
    public var cookingPlan: SBJStructureSampleCookingPlan = .alternatives(
      primary: .adjustTemperature(8), backup: nil)
    public var cookingStage: SBJStructureSampleCookingStage = .init()
    @SBJFieldPresentation(autoExpand: true)
    public var cookingMethod: SBJStructureSampleCookingMethod = .configured(.init())
    @SBJFieldPresentation(autoExpand: true)
    public var cookingStages: [SBJStructureSampleCookingStage] = [.init(), .init()]
    public var optionalCourse: SBJStructureSampleCourse? = nil
    public var optionalServings: Int? = 4
    public var optionalChefNote: String? = nil

    // MARK: - Ingredients and preparation steps

    @SBJArray(
      elementName: \SBJStructureSampleIngredient.name, minCount: 1, maxCount: 30,
      uniqueBy: \SBJStructureSampleIngredient.id)
    @SBJArrayPresentation(reorderable: true)
    public var ingredients = [
      SBJStructureSampleIngredient(
        name: "Red bell pepper", quantity: 2, unit: .item, preparation: "sliced"),
      SBJStructureSampleIngredient(
        name: "Cauliflower", quantity: 500, unit: .gram, preparation: "cut into florets"),
      SBJStructureSampleIngredient(
        name: "Yellow onion", quantity: 1, unit: .item, preparation: "sliced"),
      SBJStructureSampleIngredient(name: "Olive oil", quantity: 2.5, unit: .tablespoon),
      SBJStructureSampleIngredient(name: "Pasta", quantity: 340, unit: .gram),
    ]

    @SBJArray(
      elementName: \SBJStructureSampleStep.title, minCount: 1, maxCount: 20,
      uniqueBy: \SBJStructureSampleStep.id)
    @SBJArrayPresentation(reorderable: true)
    public var steps = [
      SBJStructureSampleStep(
        title: "Roast the vegetables",
        instruction:
          "Roast the peppers, cauliflower, and onion at 220°C until browned at the edges and tender."
      ),
      SBJStructureSampleStep(
        title: "Cook the pasta",
        instruction: "Cook the pasta until al dente, reserving a little cooking water."
      ),
      SBJStructureSampleStep(
        title: "Combine",
        instruction:
          "Toss the pasta and roasted vegetables with olive oil. Add reserved cooking water as needed."
      ),
    ]

    // MARK: - Pantry and collection identity coverage
    // Names are independent of storage keys and IDs.
    @SBJOptional(required: false, elementName: \SBJStructureSampleIngredient.name)
    public var garnish: SBJStructureSampleIngredient? = .init(name: "Parsley")

    @SBJOptional(required: false, elementName: \SBJStructureSampleIngredient.name)
    public var optionalGarnish: SBJStructureSampleIngredient? = nil

    @SBJDictionary(elementName: \SBJStructureSampleIngredient.name)
    public var pantryByID: [String: SBJStructureSampleIngredient] = [
      "stock-001": .init(name: "Olive oil"),
      "stock-002": .init(name: "Olive oil", quantity: 2),
    ]

    public var pantryByKey: [String: SBJStructureSampleIngredient] = [
      "reserve": .init(name: "Flour")
    ]

    @SBJSet(elementName: \SBJStructureSampleIngredient.name)
    public var garnishChoices: Set<SBJStructureSampleIngredient> = [
      .init(name: "Parsley"), .init(name: "Basil"), .init(name: "Parsley", quantity: 2),
    ]

    public var ingredientBatches: [[SBJStructureSampleIngredient]] = [
      [.init(name: "Carrot"), .init(name: "Onion")], [],
    ]
    public var optionalIngredientBatch: [SBJStructureSampleIngredient]? = []
    public var absentIngredientBatch: [SBJStructureSampleIngredient]? = nil

    // MARK: - Recipe classification and notes

    @SBJSet(minCount: 1, maxCount: 12)
    @SBJSetPresentation()
    public var tags: Set<String> = ["Weeknight", "Vegetarian", "Roasted"]

    @SBJDictionary(maxCount: 12)
    public var substitutions: [String: String] = [
      "Red bell pepper": "Orange bell pepper",
      "Pasta": "Whole-wheat pasta",
    ]

    @SBJString(maxLength: 1_000)
    @SBJStringPresentation(.sheetEdit)
    public var notes: String? = "Add red-pepper flakes at the table for anyone who wants more heat."

    @SBJFieldPresentation()
    public var editorDisplayName: String {
      get { name }
      set { name = newValue }
    }

    @SBJUUID(nonzero: true)
    public var identifier = UUID()

    @SBJFieldPresentation(exclude: true)
    public var importSource = "Sample recipe collection"

  }

#endif
