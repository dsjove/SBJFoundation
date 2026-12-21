import SBJStructuredSemantics
import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Structural evidence representations")
struct SBJEncodingValueTests {
    private func encoder(anchors: Bool, maximumBytes: Int) throws -> SBJStructuralEncoder {
        try .init(encoding: .yaml(anchors: anchors), context: .init(nomenclature: .essential, maximumUTF8Bytes: maximumBytes))
    }

    @Test func exactNumbersAndLiteralDictionaryKeys() throws {
        let value = SBJSchemaValue.dictionary([
            .init(key: .text("*"), value: .unsigned(UInt64.max)),
            .init(key: .signed(0), value: .decimal(Decimal(string: "0.12345678901234567890123456789")!)),
            .init(key: .text("0"), value: .text("null\n&anchor\t\"quote\"\\")),
            .init(key: .null, value: .bool(false))
        ])
        let encoded = try encoder(anchors: false, maximumBytes: 100_000).encode(value)
        #expect(encoded.text.contains(String(UInt64.max)))
        #expect(encoded.text.contains("0.12345678901234567890123456789"))
        #expect(encoded.text.contains(#""kind": "text", "value": "*""#))
        #expect(encoded.text.contains(#""kind": "signed", "value": 0"#))
        #expect(encoded.text.contains(#""kind": "text", "value": "0""#))
        #expect(encoded.text.contains(#"null\u000A&anchor\u0009\"quote\"\\"#))
        #expect(encoded.utf8Bytes == encoded.text.utf8.count)
    }

    @Test func optionalAnchorsShareOnlyExactRepeatedEvidence() throws {
        let common = SBJSchemaValue.object(["description": .text(String(repeating: "literal &text* ", count: 20)), "quantity": .signed(1)])
        let changed = SBJSchemaValue.object(["description": .text(String(repeating: "literal &text* ", count: 20)), "quantity": .signed(2)])
        let value = SBJSchemaValue.array([common, common, changed])
        let plain = try encoder(anchors: false, maximumBytes: 100_000).encode(value)
        let anchored = try encoder(anchors: true, maximumBytes: 100_000).encode(value)
        #expect(anchored.utf8Bytes < plain.utf8Bytes)
        #expect(!plain.text.contains("&a1 "))
        #expect(anchored.text.contains("&a1 "))
        #expect(anchored.text.contains("*a1"))
        #expect(anchored.text.contains(#""kind": "signed", "value": 2"#))
        #expect(try encoder(anchors: true, maximumBytes: 100_000).encode(value).text == anchored.text)
    }

    @Test func budgetRejectsRatherThanReturningPartialEvidence() throws {
        let value = SBJSchemaValue.text("café — λ")
        let exact = try encoder(anchors: false, maximumBytes: 10_000).encode(value)
        #expect(exact.utf8Bytes > exact.characterCount)
        #expect(try encoder(anchors: false, maximumBytes: exact.utf8Bytes).encode(value).text == exact.text)
        #expect(throws: SBJEncodingError.resourceLimit) {
            try encoder(anchors: false, maximumBytes: exact.utf8Bytes - 1).encode(value)
        }
    }

    @Test func representationInstructionsOnlyAppearWithConnectedCapabilities() throws {
        let guidance = try encoder(anchors: false, maximumBytes: 100_000).instructions
        let disconnected = SBJAIInstructions(context: .init(capabilities: [], domainInstructions: "", enablesNaturalConversation: true, verbosity: .concise, knowledgeGuidance: nil, encodingGuidance: guidance, strategyGuidance: nil, examples: nil, dataDefinition: nil)).text
        let connected = SBJAIInstructions(context: .init(capabilities: [.staticDiscovery], domainInstructions: "", enablesNaturalConversation: true, verbosity: .concise, knowledgeGuidance: nil, encodingGuidance: guidance, strategyGuidance: nil, examples: nil, dataDefinition: nil)).text
        #expect(!disconnected.contains(guidance))
        #expect(connected.contains(guidance))
    }
}
