public struct IdentityTransformer<Value: Equatable>: ValueTransforming {
	public init() {}

	public func encode(_ value: Value) -> Value {
		value
	}

	public func decode(_ value: Value, previous: Value?) -> Value? {
		value
	}
}
