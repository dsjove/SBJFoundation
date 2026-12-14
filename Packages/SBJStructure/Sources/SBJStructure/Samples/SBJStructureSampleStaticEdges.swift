#if DEBUG
import SBJLocalization

/// Debug-only supplemental types for static catalog edge cases not represented by the canonical recipe sample.
@SBJStructure
public struct SBJStructureSampleEdgeItem: Codable, Hashable {
    @SBJDesignatedInit
    public init(name: String = "runtime item name", rank: Int = 3) {
        self.name = name
        self.rank = rank
    }
    public var name = "runtime item name"
    @SBJInteger(range: 1...30)
    public var rank = 3
    public static let rankNomenclature = SBJNomenclature(title: "Training rank", summary: "Relative position", details: "Used to compare training levels.", aliases: ["Tier"])
}

@SBJStructure
public enum SBJStructureSampleEdgeChoice: Codable {
    case none
    case named(label: String)
    case numeric(label: Int)
    case absent(item: SBJStructureSampleEdgeItem)
}

@SBJStructure
public struct SBJStructureSampleEdgeModel {
    public init() {}
    @SBJInteger(range: 1...20)
    public var rank = 9
    public static let rankNomenclature = SBJNomenclature(title: "Experience level", summary: "Experience tier", details: "Used for level-dependent calculations.", aliases: ["Level", "XP"])
    public let fixed = "runtime immutable value"
    public var computed: Int {
        preconditionFailure("Static edge sample computed property must not be evaluated")
    }
    public var nested: [[String: [SBJStructureSampleEdgeItem]?]]? = nil
    @SBJDictionary(key: [SBJStringRules(minLength: 2)], value: [SBJIntegerRules(min: 0)])
    public var lookup: [String: Int] = [:]
    public var choice: SBJStructureSampleEdgeChoice = .none
    @SBJFieldPresentation(exclude: true)
    public var hidden = "runtime hidden value"
    @SBJExclude
    public var excluded = "runtime excluded value"

    public static let calculateNomenclature = SBJNomenclature(title: "Calculate", summary: "An example calculation", aliases: ["Compute"], children: ["factor": .init(title: "Multiplier", aliases: ["Scale"])])

    public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
        method.sourceName == "calculate" ? .calculation : .unspecified
    }

    public func calculate(factor: Int) -> Int {
        preconditionFailure("Static edge sample method must not be invoked")
    }

    public func calculate(factor: Double) -> Double {
        preconditionFailure("Static edge sample overload must not be invoked")
    }
}

@SBJStructure
public indirect enum SBJStructureSampleRecursiveChoice: Codable {
    case end
    case nested(value: SBJStructureSampleRecursiveChoice)
}
#endif
