#if DEBUG
import Observation
import SBJLocalization

/// A recipe pantry whose identity remains stable across changes.
@SBJStructure
public final class SBJStructureSampleReferencePantry {
	public init(quantity: Int = 4) {
		self.quantity = quantity
	}

	@SBJInteger(range: 0...20)
	public var quantity: Int
	public var relatedPantry: SBJStructureSampleReferencePantry?
	public private(set) var adjustmentCount = 0

	@SBJExcludeFromStructuralEquivalence
	@SBJExclude
	public var transientCount = 0

	private var inventoryRevision = 0

	public static let adjustNomenclature = SBJNomenclature(title: "Adjust quantity")

	public func adjust(by amount: Int) {
		quantity += amount
		adjustmentCount += 1
	}

	public func reviseInventory() {
		inventoryRevision += 1
	}
}

@SBJStructureExtension
extension SBJStructureSampleReferencePantry {
	public static let quantityNomenclature = SBJNomenclature(title: "Quantity", aliases: ["Stock"])
	public var doubledQuantity: Int {
		get { quantity * 2 }
		set { quantity = newValue / 2 }
	}
}

/// A context-free reference value with a complete reconstruction initializer.
@SBJStructure
public final class SBJStructureSampleReferenceIngredient {
	public var quantity: Int

	public init(quantity: Int = 1) {
		self.quantity = quantity
	}
}

/// Immutable links whose reference members retain their own Swift setters.
@SBJStructure
public struct SBJStructureSampleReferenceAccess {
	public init() {}
	public let reference = SBJStructureSampleReferenceIngredient()
	public let optionalReference: SBJStructureSampleReferenceIngredient? = .init()
	public var references: [SBJStructureSampleReferenceIngredient] { [reference] }
	public let mapping: [String: SBJStructureSampleReferenceIngredient] = ["reserve": .init()]
	public let fixed = SBJStructureSampleEdgeItem()
	public var replaceableReference = SBJStructureSampleReferenceIngredient() {
		didSet { replacementCount += 1 }
	}
	public private(set) var replacementCount = 0
}

/// Observation and actor isolation are independent of the structural contract.
@MainActor
@Observable
@SBJStructure
public final class SBJStructureSampleObservableOven {
	public init() {}

	@SBJInteger(range: 0...250)
	public var temperature = 180 {
		didSet { requestCount += 1 }
	}

	public private(set) var requestCount = 0
	public let name = "Oven"

	public static let temperatureNomenclature = SBJNomenclature(title: "Temperature")
	public static let turnOffNomenclature = SBJNomenclature(title: "Turn off")

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		method.sourceName == "turnOff" ? .externalCommand : .unspecified
	}

	public func turnOff() {
		temperature = 0
	}
}
#endif
