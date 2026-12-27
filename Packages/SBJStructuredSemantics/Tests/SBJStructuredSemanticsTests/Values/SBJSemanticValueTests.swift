import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredSemantics

struct SBJSemanticValueTests {
	@Test func operandsPreserveLiteralKeysAndNumericPrecision() {
		let dictionary = SBJSchemaValue.dictionary([
			.init(key: .text("*"), value: .unsigned(UInt64.max)),
			.init(key: .text("0"), value: .unsigned(0))
		])
		#expect(dictionary.swiftOperand(as: [String: UInt64].self) as? [String: UInt64] == ["*": UInt64.max, "0": 0])
		let array = SBJSchemaValue.array([.signed(7), .null])
		#expect(array.swiftOperand(as: [Int?].self) as? [Int?] == [7, nil])
		#expect(array.swiftOperand(as: [Int].self) == nil)
		let duplicate = SBJSchemaValue.dictionary([.init(key: .text("A"), value: .signed(1)), .init(key: .text("A"), value: .signed(2))])
		#expect(duplicate.swiftOperand(as: [String: Int].self) == nil)
		#expect(SBJSchemaValue.signed(256).swiftOperand(as: UInt8.self) == nil)
		#expect(SBJSchemaValue.number(1.5).swiftOperand(as: Int.self) == nil)
		#expect(SBJSchemaValue.bool(true).swiftOperand(as: Int.self) == nil)
	}

	// Ordinary public Swift protocols, independent of structural model metadata.
	private struct LiteralCode: LosslessStringConvertible, Equatable {
		let description: String
		init?(_ description: String) {
			guard description.hasPrefix("code:") else { return nil }
			self.description = description
		}
	}

	private struct DecodedCode: Decodable, Equatable {
		let code: String
		init(from decoder: any Decoder) throws {
			code = try decoder.singleValueContainer().decode(String.self)
		}
	}

	@Test func scalarOperandsUseDeclaredConstructionProtocols() {
		#expect(SBJSchemaValue.text("42").swiftOperand(as: Int.self) as? Int == 42)
		#expect(SBJSchemaValue.text(" 42").swiftOperand(as: Int.self) == nil)
		#expect(SBJSchemaValue.text("1.5").swiftOperand(as: Int.self) == nil)
		#expect(SBJSchemaValue.text("nan").swiftOperand(as: Double.self) == nil)
		#expect(SBJSchemaValue.text("true").swiftOperand(as: Bool.self) as? Bool == true)
		#expect(SBJSchemaValue.text("code:A").swiftOperand(as: LiteralCode.self) as? LiteralCode == LiteralCode("code:A"))
		#expect(SBJSchemaValue.text("A").swiftOperand(as: LiteralCode.self) == nil)
		#expect((SBJSchemaValue.text("B").swiftOperand(as: DecodedCode.self) as? DecodedCode)?.code == "B")
		#expect(SBJSchemaValue.bool(true).swiftOperand(as: DecodedCode.self) == nil)
		#expect(SBJSchemaValue.unsigned(UInt64.max).swiftOperand(as: Decimal.self) as? Decimal == Decimal(UInt64.max))
		let uuid = UUID()
		#expect(SBJSchemaValue.text(uuid.uuidString).swiftOperand(as: UUID.self) as? UUID == uuid)
		let date = Date(timeIntervalSince1970: 123)
		#expect(SBJSchemaValue.date(date).swiftOperand(as: Date.self) as? Date == date)
		#expect(SBJSchemaValue.date(date).swiftOperand(as: Double.self) == nil)
	}

	@Test func exactNumericLiteralUsesNumericDecodableContract() {
		let literal = "1234567890.123456789"
		let expected = Decimal(string: literal, locale: Locale(identifier: "en_US_POSIX"))
		#expect(expected != nil)
		#expect(SBJSchemaValue.text(literal).swiftOperand(as: Decimal.self) as? Decimal == expected)
		#expect(SBJSchemaValue.text(literal).swiftOperand(as: String.self) as? String == literal)
		#expect(SBJSchemaValue.text(" 1").swiftOperand(as: Decimal.self) == nil)
		#expect(SBJSchemaValue.text("1.2x").swiftOperand(as: Decimal.self) == nil)
		#expect(SBJSchemaValue.text("[1]").swiftOperand(as: Decimal.self) == nil)
		#expect(SBJSchemaValue.text("true").swiftOperand(as: Decimal.self) == nil)
	}

	@Test func valueBoundsNeverReturnPartialEvidence() throws {
		var readBudget = SBJRuntimeEvidenceBudget(nodes: 2, bytes: 8)
		#expect(throws: SBJSemanticValueError.resourceLimit) {
			try SBJSchemaValue.readBounded("more than eight bytes", options: .all, budget: &readBudget)
		}
		var operandBudget = SBJRuntimeEvidenceBudget(nodes: 2, bytes: 8)
		#expect(throws: SBJSemanticValueError.resourceLimit) {
			try SBJSchemaValue.text("more than eight bytes").bounded(using: &operandBudget)
		}
		var valid = SBJRuntimeEvidenceBudget(nodes: 2, bytes: 8)
		#expect(try SBJSchemaValue.readBounded("literal", options: .all, budget: &valid) == .text("literal"))
		#expect(SBJSchemaValue.read(Optional<Int>.none as Any, options: .all) == .null)
	}
	#if DEBUG
	@Test func literalCaseIdentityUsesDeclaredEnumeration() {
		let course = SBJStructureSampleCourse.breakfast
		#expect(SBJSchemaValue.text(course.sbjCaseName).swiftOperand(as: SBJStructureSampleCourse.self) as? SBJStructureSampleCourse == course)
		#expect(SBJSchemaValue.text("unknown").swiftOperand(as: SBJStructureSampleCourse.self) == nil)
	}

	@Test func constructsDeclaredWritableSampleAndEnforcesConstraints() throws {
		let value = SBJSchemaValue.object(["caloriesPerServing": .signed(500)])
		let nutrition = try #require(value.swiftOperand(as: SBJStructureSampleNutrition.self) as? SBJStructureSampleNutrition)
		#expect(nutrition.caloriesPerServing == 500)
		#expect(nutrition.proteinGrams == SBJStructureSampleNutrition().proteinGrams)
		#expect(SBJSchemaValue.object(["caloriesPerServing": .signed(3000)]).swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
		#expect(SBJSchemaValue.object(["unknown": .signed(1)]).swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
	}
	#endif
}
