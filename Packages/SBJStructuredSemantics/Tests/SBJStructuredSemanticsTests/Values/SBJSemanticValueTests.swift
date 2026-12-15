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
