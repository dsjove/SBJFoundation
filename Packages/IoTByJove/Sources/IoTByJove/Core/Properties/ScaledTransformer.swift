import SBJLocalization
import SBJStructure

/// Maps normalized values to integer device levels, truncating toward zero.
@SBJStructure
public struct ScaledTransformer<Encoded: FixedWidthInteger>: ValueTransforming {
	public typealias Published = Double
	@SBJInteger(min: 1)
	public let magnitude: Encoded
	private static var magnitudeNomenclature: SBJNomenclature {
		.init(title: "Scale magnitude", summary: "Positive integer representing the normalized upper endpoint.")
	}

	public init(_ magnitude: Encoded) {
		precondition(magnitude > 0, "Scale magnitude must be positive")
		self.magnitude = magnitude
	}

	private var lowerBound: Encoded {
		Encoded.isSigned ? 0 - magnitude : 0
	}

	public func encode(_ value: Double) -> Encoded {
		let lower = Encoded.isSigned ? -1.0 : 0.0
		let normalized = value.clamped(to: lower...1.0)
		// Double may round large integer maxima up beyond the representable range.
		if normalized == 1 { return magnitude }
		if normalized == lower { return lowerBound }
		return Encoded(normalized * Double(magnitude)).clamped(to: lowerBound...magnitude)
	}

	public func decode(_ value: Encoded, previous: Double?) -> Double? {
		Double(value.clamped(to: lowerBound...magnitude)) / Double(magnitude)
	}
}
