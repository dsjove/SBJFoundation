import Foundation
import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Review value presentation")
struct SBJReviewValueTests {
	@Test func exactScalarValues() {
		#expect(SBJSchemaValue.signed(5).reviewText == "5")
		#expect(SBJSchemaValue.unsigned(UInt64.max).reviewText == String(UInt64.max))
		#expect(SBJSchemaValue.decimal(Decimal(string: "0.1234567890123456789")!).reviewText == "0.1234567890123456789")
		#expect(SBJSchemaValue.text("").reviewText == "“”")
		#expect(SBJSchemaValue.text("Rogue").reviewText == "“Rogue”")
		#expect(SBJSchemaValue.measurement(amount: 5, unit: "ft").reviewText == "5 ft")
	}

	@Test func nestedValuesUseReadableFields() {
		let value = SBJSchemaValue.enumeration(caseName: "Range", payload: [
			"Maximum": .signed(20),
			"Minimum": .signed(1)
		])
		#expect(value.reviewText == "Range (Maximum: 20, Minimum: 1)")
		#expect(SBJSchemaValue.array([.signed(1), .text("Rogue")]).reviewText == "[1, “Rogue”]")
	}
}
