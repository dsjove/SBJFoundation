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

	@Test func numericLiteralsUseTheDestinationType() {
		let integer = SBJSchemaValue.text(String(UInt64.max))
		#expect(integer.swiftOperand(as: UInt64.self) as? UInt64 == UInt64.max)
		#expect(SBJSchemaValue.text(String(Int64.min)).swiftOperand(as: Int64.self) as? Int64 == Int64.min)
		#expect(SBJSchemaValue.text("75").swiftOperand(as: Double.self) as? Double == 75)
		#expect(SBJSchemaValue.text("-7.5e1").swiftOperand(as: Float.self) as? Float == -75)
		#expect(SBJSchemaValue.text("007").swiftOperand(as: String.self) as? String == "007")
		#expect(SBJSchemaValue.text("256").swiftOperand(as: UInt8.self) == nil)
		#expect(SBJSchemaValue.text("1.5").swiftOperand(as: Int.self) == nil)
		#expect(SBJSchemaValue.text("true").swiftOperand(as: Bool.self) == nil)
		let precise = "1234567890.123456789"
		#expect(SBJSchemaValue.text(precise).swiftOperand(as: Decimal.self) as? Decimal ==
			Decimal(string: precise, locale: Locale(identifier: "en_US_POSIX")))
		for invalid in ["75%", "75 rpm", "75.2.1", " 75", "75\n", "nan", "inf", "0x1p2", "1,000", "1+2", ""] {
			#expect(SBJSchemaValue.text(invalid).swiftOperand(as: Double.self) == nil)
			#expect(SBJSchemaValue.text(invalid).swiftOperand(as: Decimal.self) == nil)
			#expect(SBJSchemaValue.text(invalid).swiftOperand(as: Int.self) == nil)
		}
		#expect(SBJSchemaValue.text("1e400").swiftOperand(as: Double.self) == nil)
		let optionalValues = SBJSchemaValue.array([.text("75"), .null])
		#expect(optionalValues.swiftOperand(as: [Double?].self) as? [Double?] == [75, nil])
		#expect(SBJSchemaValue.number(75).swiftOperand(as: Decimal.self) as? Decimal == Decimal(75))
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
	@Test func customStringScalarRoundTripAndOpaqueSemanticLeaf() throws {
		let literal = "B\n7"
		let code = try #require(SBJStructureSampleBinCode(literal))
		let type = SBJStructureSampleBinCode.self
		#expect(SBJSchemaValue.read(code, options: .all) == .text(literal))
		#expect(SBJSchemaValue.text(literal).swiftOperand(as: type) as? SBJStructureSampleBinCode == code)
		#expect(SBJSchemaValue.text(literal).swiftOperand(as: SBJStructureSampleBinCode?.self) as? SBJStructureSampleBinCode == code)
		#expect(SBJSchemaValue.text("B 7").swiftOperand(as: type) == nil)
		#expect(SBJSchemaValue.object(["aisle": .text("B"), "number": .signed(7)]).swiftOperand(as: type) == nil)
		var budget = SBJRuntimeEvidenceBudget(nodes: 2, bytes: 2)
		#expect(throws: SBJSemanticValueError.resourceLimit) {
			try SBJSchemaValue.readBounded(code, options: .all, budget: &budget)
		}
		let catalog = SBJStructuralSemanticCatalog(type: type, options: .all, maximumDepth: 8)
		let declaration = try #require(catalog.declaration(at: []))
		#expect(declaration.kind == .leaf && declaration.hasValue && !declaration.hasChildren)
		#expect(catalog.declarations.count == 1)
		#expect(!type.sbjProperties.isEmpty)
		let description = try SBJPathNavigation(catalog: catalog, source: .declarations, limit: 100).describe(.init(keys: []))
		#expect(description.valueFormat == type.stringFormat)
		#expect(description.children.isEmpty)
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
