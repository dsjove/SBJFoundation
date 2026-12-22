#if DEBUG
import SBJLocalization

/// Read-only and excluded field shapes in nested structural traversal.
@SBJStructure
public struct SBJStructureSampleReadOnlyChild {
	public init() {}
	public var value: String = "writable-token"
	public let identifier: String = "immutable-token"
	public var derived: String { "derived-token" }
	public var editableComputed: String {
		get { value }
		set { value = newValue }
	}
	@SBJFieldPresentation(exclude: true)
	public var excluded: String = "excluded-token"
}

@SBJStructure
public enum SBJStructureSampleReadOnlyChoice {
	case automatic
	case child(SBJStructureSampleReadOnlyChild)
}

@SBJStructure
public struct SBJStructureSampleReadOnlyRoot {
	public init() {}
	public var child: SBJStructureSampleReadOnlyChild = .init()
	public var optionalChild: SBJStructureSampleReadOnlyChild? = .init()
	public var children: [SBJStructureSampleReadOnlyChild] = [.init()]
	public var namedChildren: [String: SBJStructureSampleReadOnlyChild] = ["Entry": .init()]
	public var choice: SBJStructureSampleReadOnlyChoice = .child(.init())
}

#endif
