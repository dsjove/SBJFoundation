#if DEBUG
import SBJLocalization

/// Live cooking equipment, separate from the serializable recipe instructions.
@SBJStructure
public final class SBJStructureSampleOvenTemperature: SBJProspectiveInvariantCheckable {
    public init() {}
    public var name: String { "Oven" }
    @SBJFieldPresentation(excludeFrom: .editor)
    public var observedTemperature: Double? = nil
    public var available = true
    public private(set) var requestCount = 0
    @SBJExclude private var target = 180.0

    @SBJFieldPresentation(excludeFrom: .editor)
    @SBJNumber(range: 0...250)
    public var targetTemperature: Double {
        get { target }
        set { target = newValue; requestCount += 1 }
    }

    public func precheck<Value>(_ property: KeyPath<SBJStructureSampleOvenTemperature, Value>,
                                setting value: Value, at path: SBJValidationKeyPath) throws {
        guard available else { throw SBJValidationError(value, at: path, "Oven unavailable") }
    }
}

extension SBJStructureSampleOvenTemperature: SBJStructuralPropertyOverlay {
    public static var propertyOverlay: SBJPropertyOverlay<SBJStructureSampleOvenTemperature> {
        .init(read: \.observedTemperature, write: \.targetTemperature)
    }
}

@SBJStructure
public final class SBJStructureSampleLiveCooking {
    public init() {}
    public let ovenTemperature = SBJStructureSampleOvenTemperature()
}
#endif
