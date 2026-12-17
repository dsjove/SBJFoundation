/// Converts application values to device values and interprets incoming feedback.
public protocol ValueTransforming {
	associatedtype Published: Equatable
	associatedtype Encoded: Equatable

	func encode(_ value: Published) -> Encoded
	func decode(_ value: Encoded, previous: Published?) -> Published?
}

public extension ValueTransforming {
	func decode(_ value: Encoded) -> Published? {
		decode(value, previous: nil)
	}
}
