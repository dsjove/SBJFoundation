#if DEBUG
import SBJLocalization

/// Method discovery edge cases: overloaded, excluded and unsupported signatures.
@SBJStructure
public struct SBJStructureSampleMethodDispatch {
	public init() {}
	public var value = 2
	public static let formatNomenclature = SBJNomenclature(title: "Format value", children: ["number": .init(title: "Number to format")])
	public static let valueAfterAddingNomenclature = SBJNomenclature(title: "Projected value")
	public static let addNomenclature = SBJNomenclature(title: "Add value")
	public static let excludedNomenclature = SBJNomenclature(title: "Excluded")
	public static let asyncMethodNomenclature = SBJNomenclature(title: "Async")
	public static let orphan_inputNomenclature = SBJNomenclature(title: "Not a method definition")
	public func orphan(_ input: Int) -> Int { input }
	public func unlabelledHelper() -> Int { value }

	public func format(_ number: Int) -> String { "integer \(number)" }
	public func format(_ text: String) -> String { "text \(text)" }
	public func valueAfterAdding(_ amount: Int) -> Int { value + amount }
	public mutating func add(_ amount: Int) { value += amount }

	@SBJExclude public func excluded() -> Int { value }
	private func privateHelper() -> Int { value }
	public static func staticHelper() -> Int { 1 }
	public func generic<T>(_ input: T) -> T { input }
	public func asyncMethod() async -> Int { value }
	public func variadic(_ values: Int...) -> Int { values.count }
	public func inoutMethod(_ input: inout Int) { input += 1 }
	public func closureMethod(_ body: () -> Int) -> Int { body() }
}

@SBJStructure
public struct SBJStructureSampleImmutableReceiver {
	public init() {}
	public let fixed = SBJStructureSampleMethodDispatch()
}

#endif
