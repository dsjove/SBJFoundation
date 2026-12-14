#if os(macOS) && canImport(SwiftUI)
import AppKit
import Testing
@testable import SBJUIVocabulary

/// Exercises the production native command editor, not SwiftUI's body or a
/// duplicate keyboard mapping. Actual responder routing still needs UI testing.
@Suite @MainActor
struct SBJCommandTextViewTests {
    @Test func returnSubmitsAndOptionReturnReplacesSelection() throws {
        let editor = SBJCommandTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 100))
        editor.isRichText = false
        editor.string = "first SECOND third"
        editor.setSelectedRange(NSRange(location: 6, length: 6))
        var submissions = 0
        editor.send = { submissions += 1 }
        let newline = try key(.option)
        editor.keyDown(with: newline)
        #expect(editor.string == "first \n third")
        #expect(editor.selectedRange() == NSRange(location: 7, length: 0))
        #expect(submissions == 0)
        editor.keyDown(with: try key([]))
        #expect(submissions == 1)
        #expect(editor.string == "first \n third")
    }

    private func key(_ modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                                     timestamp: 0, windowNumber: 0, context: nil,
                                     characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
    }
}
#endif
