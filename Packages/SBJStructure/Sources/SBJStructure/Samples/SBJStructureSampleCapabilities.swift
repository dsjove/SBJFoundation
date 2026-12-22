#if DEBUG
import SBJLocalization

/// A live oven controller is discoverable and validatable, not a document value.
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class SBJStructureSampleLiveOven {
	public init() {}

	@SBJInteger(range: 0...250)
	public var temperature = 180

	public var status = ""

	public static let temperatureNomenclature = SBJNomenclature(title: "Temperature")
}

/// A recipe note has meaningful content but is not a comparison witness.
@SBJStructure(structuralEquivalence: false, hasContent: true)
public struct SBJStructureSampleUncomparedNote {
	public init() {}

	public var text = ""

	public static let textLengthNomenclature = SBJNomenclature(title: "Text length")

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		method.sourceName == "textLength" ? .calculation : .unspecified
	}

	public func textLength() -> Int { text.count }
}

/// An inventory code has exact stored state without content classification.
@SBJStructure(structuralEquivalence: true, hasContent: false)
public struct SBJStructureSampleInventoryCode {
	public init() {}

	public var code = ""
}

/// Active payload discovery and validation remain independent of content.
@SBJStructure(structuralEquivalence: true, hasContent: false)
public enum SBJStructureSampleOvenSelection {
	case unselected
	case oven(SBJStructureSampleReferenceIngredient)
	case nutrition(SBJStructureSampleNutrition)
}

/// A simple case catalog can omit comparison as well.
@SBJStructure(structuralEquivalence: false, hasContent: false)
public enum SBJStructureSampleOvenMode {
	case off
	case baking
}
#endif
