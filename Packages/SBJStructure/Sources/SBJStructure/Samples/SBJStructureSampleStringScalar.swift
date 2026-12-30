#if DEBUG
import SBJLocalization

/// A two-line inventory bin code. The newline is part of the value, not whitespace to trim.
@SBJStructure
public struct SBJStructureSampleBinCode: Equatable, SBJStructuralStringScalar {
	public let aisle: String
	public let number: Int

	public static let nomenclature = SBJNomenclature(title: "Bin code", aliases: ["Storage label"])
	public static let stringFormat = "Two lines. First A or B; second a single digit from 1 to 9."

	public init?(_ description: String) {
		let lines = description.split(separator: "\n", omittingEmptySubsequences: false)
		guard lines.count == 2, ["A", "B"].contains(String(lines[0])),
			  let number = Int(lines[1]), (1...9).contains(number), String(number) == String(lines[1]) else { return nil }
		self.aisle = String(lines[0])
		self.number = number
	}
}

extension SBJStructureSampleBinCode {
	public var description: String { "\(aisle)\n\(number)" }
}

@SBJStructure(structuralEquivalence: false)
public final class SBJStructureSampleBin: SBJStructuralPropertyOverlay, SBJProspectiveInvariantCheckable {
	public private(set) var observed: SBJStructureSampleBinCode?
	public var available = true
	public private(set) var assignments = 0
	private var requested: SBJStructureSampleBinCode

	public init() { requested = SBJStructureSampleBinCode("A\n1")! }

	public static var propertyOverlay: SBJPropertyOverlay<SBJStructureSampleBin> {
		.init(read: \.observed, write: \.control)
	}

	public var control: SBJStructureSampleBinCode {
		get { requested }
		set { requested = newValue; assignments += 1 }
	}
	public func precheck<Value>(
		_ property: KeyPath<SBJStructureSampleBin, Value>,
		setting value: Value,
		at path: SBJValidationKeyPath
	) throws {
		guard available && (property as AnyKeyPath) == (\SBJStructureSampleBin.control as AnyKeyPath) else {
			throw SBJValidationError(value, at: path, "Bin unavailable")
		}
	}
	public func observe(_ value: SBJStructureSampleBinCode) { observed = value }
}

@SBJStructure(structuralEquivalence: false)
public final class SBJStructureSampleBinRoot {
	public let bin = SBJStructureSampleBin()
	public init() {}
}
#endif
