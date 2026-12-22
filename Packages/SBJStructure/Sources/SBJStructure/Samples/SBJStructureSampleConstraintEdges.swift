#if DEBUG
import SBJLocalization

/// Supplemental constraint shapes, independent of any presentation or reporting.
@SBJStructure
public struct SBJStructureSampleConstraintEdges {
	public init() {}

	@SBJInteger(min: 1, max: 20) public var score: Int = 10
	@SBJNumber(max: 10.0) public var number: Double = 5
	@SBJString(allowedValues: ["Small", "Large"], pattern: "[A-Za-z]+") public var size: String = "Small"
	@SBJUnitValue(min: 2) public var mass: UnitValue<MassUnit> = .init(3, unit: .gram)
	@SBJDictionary(key: [SBJStringRules(allowedValues: ["one", "two"])], value: [SBJIntegerRules(min: 1, max: 20)])
	public var scores: [String: Int] = ["one": 10]
	@SBJDictionary(key: [SBJStringRules(allowedValues: ["strength"])], value: [SBJIntegerRules(min: 1, max: 20)])
	public var singleKeyScores: [String: Int] = ["strength": 10]
}
#endif
