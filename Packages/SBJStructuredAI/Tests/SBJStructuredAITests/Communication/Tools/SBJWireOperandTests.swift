import SBJStructuredSemantics
import Foundation
import Testing
import SBJStructure
@testable import SBJStructuredAI

@Suite("Typed operand transport")
struct SBJWireOperandTests {
    private func literal(_ kind: SBJWireScalar.Kind, _ value: String) throws -> SBJSchemaValue {
        try SBJWireScalar(kind: kind, value: value).decodeValue(index: 0)
    }

    @Test func exactNestedValuesAndLiteralKeys() throws {
        let dictionary = try literal(.dictionary, #"[{"key":{"kind":"text","value":"*"},"value":{"kind":"unsigned","value":"18446744073709551615"}},{"key":{"kind":"text","value":"0"},"value":{"kind":"unsigned","value":"0"}}]"#)
        #expect(dictionary.swiftOperand(as: [String: UInt64].self) as? [String: UInt64] == ["*": UInt64.max, "0": 0])
        let array = try literal(.array, #"[{"kind":"signed","value":"7"},{"kind":"null","value":""}]"#)
        #expect(array.swiftOperand(as: [Int?].self) as? [Int?] == [7, nil])
        #expect(array.swiftOperand(as: [Int].self) == nil)
    }

    @Test func duplicateFieldsAndIncompatibleValuesFailClosed() throws {
        #expect(throws: (any Error).self) {
            try literal(.object, #"[{"name":"x","value":{"kind":"signed","value":"1"}},{"name":"x","value":{"kind":"signed","value":"2"}}]"#)
        }
        let duplicates = try literal(.dictionary, #"[{"key":{"kind":"text","value":"a"},"value":{"kind":"signed","value":"1"}},{"key":{"kind":"text","value":"a"},"value":{"kind":"signed","value":"2"}}]"#)
        #expect(duplicates.swiftOperand(as: [String: Int].self) == nil)
        #expect(try literal(.signed, "256").swiftOperand(as: UInt8.self) == nil)
        #expect(try literal(.number, "1.5").swiftOperand(as: Int.self) == nil)
    }

    #if DEBUG
    @Test func constructsDeclaredWritableSampleAndEnforcesConstraints() throws {
        let value = try literal(.object, #"[{"name":"caloriesPerServing","value":{"kind":"signed","value":"500"}}]"#)
        let nutrition = try #require(value.swiftOperand(as: SBJStructureSampleNutrition.self) as? SBJStructureSampleNutrition)
        #expect(nutrition.caloriesPerServing == 500)
        #expect(nutrition.proteinGrams == SBJStructureSampleNutrition().proteinGrams)
        let invalid = try literal(.object, #"[{"name":"caloriesPerServing","value":{"kind":"signed","value":"3000"}}]"#)
        #expect(invalid.swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
        let unknown = try literal(.object, #"[{"name":"unknown","value":{"kind":"signed","value":"1"}}]"#)
        #expect(unknown.swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
    }
    #endif
}
