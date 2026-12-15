#if DEBUG
  import Foundation
  import SBJLocalization

  /// Shared documentation for every Recipe property whose value is a course.
  @SBJStructure
  public enum SBJStructureSampleCourse: String, Codable, CaseIterable, Hashable,
    SBJNomenclatureProviding
  {
    public static let nomenclature = SBJNomenclature(
      title: "Course",
      semanticType: "Meal Course",
      summary: "The meal category for a recipe.",
      details: "Breakfast, lunch, dinner, or dessert.",
      accessibilityHint: "Choose the meal category"
    )

    case breakfast
    case lunch
    case dinner
    case dessert
  }

  @SBJStructure
  public enum SBJStructureSampleIngredientUnit: String, Codable, CaseIterable, Hashable {
    case gram
    case kilogram
    case milliliter
    case liter
    case teaspoon
    case tablespoon
    case cup
    case item
  }

  public struct SBJStructureSampleRating: Codable, Equatable, SBJStructuralComparable, SBJSwiftExpressionRepresentable {
    public func sbjSwiftExpression(using encoder: SBJSwiftEncoder, nested: Bool) -> String {
      "SBJStructureSampleRating(value: \(value))"
    }
    public func sbjStructuralEquals(_ other: Self) -> Bool {
      value.sbjStructuralEquals(other.value)
    }
    public init(value: Int) { self.value = value }
    public var value: Int
  }

  @SBJStructure
  public struct SBJStructureSampleNutrition: Codable {
    @SBJInteger(range: 0...2_500)
    public var caloriesPerServing: Int

    @SBJNumber(range: 0...200)
    public var proteinGrams: Double

    @SBJDesignatedInit
    public init(caloriesPerServing: Int = 420, proteinGrams: Double = 14.5) {
      self.caloriesPerServing = caloriesPerServing
      self.proteinGrams = proteinGrams
    }
  }

  public enum SBJStructureSampleOperationError: Error, Equatable {
    case invalidScale, invalidServings
  }

  @SBJStructure
  public struct SBJStructureSampleIngredient: Codable, Hashable {
    public init(
      name: String = "New ingredient", quantity: Decimal = 1,
      unit: SBJStructureSampleIngredientUnit = .item, preparation: String? = nil
    ) {
      self.name = name
      self.quantity = quantity
      self.unit = unit
      self.preparation = preparation
    }
    public var id = UUID()

    @SBJString(minLength: 1, maxLength: 60)
    public var name = "New ingredient"

    @SBJNumber(range: 0...2_000)
    public var quantity: Decimal = 1

    public var unit: SBJStructureSampleIngredientUnit = .item

    @SBJString(maxLength: 80)
    public var preparation: String? = nil

    public static let scaleQuantityNomenclature = SBJNomenclature(
      title: "Scale ingredient quantity",
      summary: "Multiply this ingredient's quantity by a positive factor.",
      aliases: ["adjust quantity"],
      children: ["factor": .init(title: "Scale factor", summary: "A positive multiplier.")])
    public static let scaledQuantityNomenclature = SBJNomenclature(
      title: "Projected ingredient quantity", children: ["factor": .init(title: "Scale factor")])

    public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
      switch method.sourceName {
      case "scaledQuantity": .calculation
      case "scaleQuantity": .documentMutation
      default: .unspecified
      }
    }

    public func scaledQuantity(by factor: Decimal) -> Decimal { quantity * factor }

    public mutating func scaleQuantity(by factor: Decimal) throws {
      guard !factor.isNaN, factor > 0 else { throw SBJStructureSampleOperationError.invalidScale }
      var candidate = self
      candidate.quantity = scaledQuantity(by: factor)
      try candidate.invariant(at: .root)
      self = candidate
    }
  }

  @SBJStructure
  public struct SBJStructureSampleStep: Codable, Hashable {
    public init(title: String = "New step", instruction: String = "Describe what to do.") {
      self.title = title
      self.instruction = instruction
    }
    public var id = UUID()

    @SBJString(minLength: 1, maxLength: 50)
    public var title = "New step"

    @SBJString(minLength: 1, maxLength: 600)
    @SBJStringPresentation(.multiline)
    public var instruction = "Describe what to do."
  }

#endif
