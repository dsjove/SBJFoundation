import SBJStructure

@SBJStructure(hasContent: false)
public struct IdentityTransformer<Element: Equatable>: ValueTransforming {
	public init() {}

	public func encode(_ value: Element) -> Element {
		value
	}

	public func decode(_ value: Element, previous: Element?) -> Element? {
		value
	}
}
