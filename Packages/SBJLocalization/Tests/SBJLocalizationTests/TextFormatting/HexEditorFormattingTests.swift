import Foundation
import Testing
@testable import SBJLocalization

struct HexEditorFormattingTests {
    @Test func hexParserCoversFormattingEmptyInputAndFailures() throws {
        #expect(try "".sbjHexData() == Data())
        #expect(try "01:23_45-67.89 AB\nCD".sbjHexData() == Data([0x01, 0x23, 0x45, 0x67, 0x89, 0xAB, 0xCD]))
        #expect(try "aa bb cc".sbjHexData() == Data([0xAA, 0xBB, 0xCC]))
        #expect(throws: SBJHexError.incompleteByte) {
            try "0".sbjHexData()
        }
        #expect(throws: SBJHexError.invalidCharacter("G")) {
            try "0G".sbjHexData()
        }
        #expect("0G".sbjHexToData() == nil)
    }

    @Test func hexFormatterHasStableEditorFriendlyOutput() {
        let value = Data([0x00, 0x01, 0xAB, 0xFF])
        #expect(value.sbjHexFormat(bytesPerRow: 2) == "00 01\nAB FF")
        #expect(value.sbjHexFormat(bytesPerRow: 0) == "00\n01\nAB\nFF")
        #expect(value.sbjHexFormat(bytesPerRow: 2, indent: "  ") == "  00 01\n  AB FF")
        #expect(Data().sbjHexFormat().isEmpty)
    }
}
