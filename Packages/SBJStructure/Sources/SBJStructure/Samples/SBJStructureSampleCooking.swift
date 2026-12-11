#if DEBUG
  import Foundation
  import SBJLocalization

  @SBJStructure
  public enum SBJStructureSampleHeatSetting: Codable {
    case oven(celsius: Int, convection: Bool)
    case burner(level: Int)
  }

  /// Recipe-specific stress coverage for associated-value case editing.
  /// Includes unlabeled payload, heterogeneous labeled payloads,
  /// optional values, and collection payloads.
  @SBJStructure
  public enum SBJStructureSampleCookingInstruction: Codable {
    public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
      method.sourceName == "isOvenInstruction" ? .calculation : .unspecified
    }

    public func isOvenInstruction() -> Bool {
      if case .oven = self { return true }
      return false
    }

    case adjustTemperature(Int)
    case oven(temperature: Int, convection: Bool, explanation: String)
    case rest(start: Date, finish: Date, notes: String?)
    case substitutions(quantities: [Int], alternatives: [String: String], allergens: Set<String>)
  }

  @SBJNomenclatureEnum
  extension SBJStructureSampleCookingInstruction {
    public static let isOvenInstructionNomenclature = SBJNomenclature(
      title: "Uses an oven", summary: "Whether the instruction is for oven cooking.")
    public static let adjustTemperatureNomenclature = SBJNomenclature(
      title: "Temperature adjustment")
    public static let ovenNomenclature = SBJNomenclature(title: "Oven settings")
    public static let restNomenclature = SBJNomenclature(title: "Resting interval")
    public static let substitutionsNomenclature = SBJNomenclature(title: "Ingredient substitutions")
  }

  @SBJStructure
  public enum SBJStructureSampleCookingPlan: Codable {
    case direct(SBJStructureSampleCookingInstruction)
    case alternatives(
      primary: SBJStructureSampleCookingInstruction, backup: SBJStructureSampleCookingInstruction?)
  }

  @SBJStructure
  public struct SBJStructureSampleCookingStage: Codable {
    public init() {}
    public var title = "Roast vegetables"
    public var instruction: SBJStructureSampleCookingInstruction = .adjustTemperature(5)
    public var optionalInstruction: SBJStructureSampleCookingInstruction? = .oven(
      temperature: 220, convection: true, explanation: "Use the middle rack")
  }

  @SBJStructure
  public enum SBJStructureSampleCookingMethod: Codable {
    case automatic
    case configured(SBJStructureSampleCookingStage)
    case timed(stage: SBJStructureSampleCookingStage, minutes: Int = 20)
  }

#endif
