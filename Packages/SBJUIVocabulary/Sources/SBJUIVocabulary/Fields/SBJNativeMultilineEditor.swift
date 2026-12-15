#if canImport(SwiftUI) && !os(watchOS) && !os(tvOS)
import SwiftUI
import SBJStructure

#if os(macOS)
import AppKit

@MainActor
final class SBJCommandTextView: NSTextView {
    var send: (() -> Void)?
    var focusChanged: ((Bool) -> Void)?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { focusChanged?(true) }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted { focusChanged?(false) }
        return accepted
    }

    override func keyDown(with event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.shift, .control, .option, .command])
        // Let the input method commit marked text before treating Return as a command.
        if let send, (event.keyCode == 36 || event.keyCode == 76), !hasMarkedText() {
            if modifiers.isEmpty { send(); return }
            if modifiers == .option {
                insertText("\n", replacementRange: selectedRange())
                return
            }
        }
        super.keyDown(with: event)
    }
}

@MainActor
struct SBJNativeMultilineEditor: NSViewRepresentable {
    @Binding var draft: String
    @Binding var focused: Bool
    let focusRequest: Int
    let send: (() -> Void)?
    let presentation: SBJStringPresentationValue
    private let showsVerticalScrollIndicator: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(draft: Binding<String>, focused: Binding<Bool>, focusRequest: Int, presentation: SBJStringPresentationValue, send: (() -> Void)?, showsVerticalScrollIndicator: Bool) {
        _draft = draft
        _focused = focused
        self.focusRequest = focusRequest
        self.send = send
        self.presentation = presentation
        self.showsVerticalScrollIndicator = showsVerticalScrollIndicator
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SBJNativeMultilineEditor
        var focusRequest: Int
        init(_ parent: SBJNativeMultilineEditor) {
            self.parent = parent
            focusRequest = parent.focusRequest
        }
        func reportFocus(_ value: Bool) {
            // A focus request may be fulfilled during updateNSView.
            Task { @MainActor [weak self] in self?.parent.focused = value }
        }
        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? NSTextView else { return }
            parent.draft = editor.string
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = showsVerticalScrollIndicator
        scroll.autohidesScrollers = true
        let editor = SBJCommandTextView(frame: scroll.contentView.bounds)
        editor.delegate = context.coordinator
        editor.focusChanged = { [weak coordinator = context.coordinator] value in coordinator?.reportFocus(value) }
        editor.isRichText = false
        editor.allowsUndo = true
        editor.drawsBackground = false
        editor.font = .sbjMultilineBody
        editor.textContainerInset = .init(width: 4, height: 5)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.minSize = .zero
        editor.maxSize = .init(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.containerSize = .init(width: 0, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.widthTracksTextView = true
        scroll.documentView = editor
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? SBJCommandTextView else { return }
        scroll.hasVerticalScroller = showsVerticalScrollIndicator
        context.coordinator.parent = self
        editor.send = isEnabled ? send : nil
        editor.isEditable = isEnabled
        editor.isSelectable = isEnabled
        switch presentation.autocorrect {
        case .automatic: break
        case .enabled: editor.isAutomaticSpellingCorrectionEnabled = true
        case .disabled: editor.isAutomaticSpellingCorrectionEnabled = false
        }
        if editor.string != draft {
            editor.string = draft
            editor.setSelectedRange(.init(location: (draft as NSString).length, length: 0))
        }
        if context.coordinator.focusRequest != focusRequest, isEnabled {
            if editor.window?.makeFirstResponder(editor) == true {
                context.coordinator.focusRequest = focusRequest
            }
        }
    }

}
#elseif canImport(UIKit)
import UIKit

@MainActor
final class SBJCommandTextView: UITextView {
    var send: (() -> Void)?
    private(set) var insertsCommandNewline = false
    private(set) var isPasting = false

    override func paste(_ sender: Any?) {
        isPasting = true
        defer { isPasting = false }
        super.paste(sender)
    }

    override var keyCommands: [UIKeyCommand]? {
        guard send != nil else { return super.keyCommands }
        let submit = UIKeyCommand(input: "\r", modifierFlags: [], action: #selector(submitCommand))
        let newline = UIKeyCommand(input: "\r", modifierFlags: .alternate, action: #selector(newlineCommand))
        submit.wantsPriorityOverSystemBehavior = true
        newline.wantsPriorityOverSystemBehavior = true
        return [submit, newline] + (super.keyCommands ?? []).filter {
            $0.input != "\r" || ($0.modifierFlags != [] && $0.modifierFlags != .alternate)
        }
    }

    @objc private func submitCommand() {
        if markedTextRange != nil { unmarkText(); return }
        send?()
    }

    @objc private func newlineCommand() {
        insertsCommandNewline = true
        defer { insertsCommandNewline = false }
        insertText("\n")
    }
}

@MainActor
struct SBJNativeMultilineEditor: UIViewRepresentable {
    @Binding var draft: String
    @Binding var focused: Bool
    let focusRequest: Int
    let send: (() -> Void)?
    let presentation: SBJStringPresentationValue
    private let showsVerticalScrollIndicator: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(draft: Binding<String>, focused: Binding<Bool>, focusRequest: Int, presentation: SBJStringPresentationValue, send: (() -> Void)?, showsVerticalScrollIndicator: Bool) {
        _draft = draft
        _focused = focused
        self.focusRequest = focusRequest
        self.send = send
        self.presentation = presentation
        self.showsVerticalScrollIndicator = showsVerticalScrollIndicator
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: SBJNativeMultilineEditor
        var focusRequest: Int
        init(_ parent: SBJNativeMultilineEditor) {
            self.parent = parent
            focusRequest = parent.focusRequest
        }
        func textViewDidBeginEditing(_ textView: UITextView) { reportFocus(true) }
        func textViewDidEndEditing(_ textView: UITextView) { reportFocus(false) }
        private func reportFocus(_ value: Bool) {
            Task { @MainActor [weak self] in self?.parent.focused = value }
        }
        func textViewDidChange(_ textView: UITextView) { parent.draft = textView.text }
        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard parent.isEnabled else { return false }
            guard let editor = textView as? SBJCommandTextView,
                  text == "\n", !editor.insertsCommandNewline, !editor.isPasting, editor.markedTextRange == nil else { return true }
            guard let send = parent.send else { return true }
            send()
            return false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> SBJCommandTextView {
        let editor = SBJCommandTextView()
        editor.delegate = context.coordinator
        editor.backgroundColor = .clear
        editor.font = .sbjMultilineBody
        editor.adjustsFontForContentSizeCategory = true
        editor.textContainerInset = .init(top: 5, left: 4, bottom: 5, right: 4)
        editor.returnKeyType = send == nil ? .default : .send
        editor.isScrollEnabled = true
        editor.showsVerticalScrollIndicator = showsVerticalScrollIndicator
        editor.showsHorizontalScrollIndicator = false
        return editor
    }

    func updateUIView(_ editor: SBJCommandTextView, context: Context) {
        editor.showsVerticalScrollIndicator = showsVerticalScrollIndicator
        context.coordinator.parent = self
        editor.send = isEnabled ? send : nil
        editor.returnKeyType = send == nil ? .default : .send
        editor.isEditable = isEnabled
        editor.isSelectable = isEnabled
        switch presentation.autocorrect {
        case .automatic: editor.autocorrectionType = .default
        case .enabled: editor.autocorrectionType = .yes
        case .disabled: editor.autocorrectionType = .no
        }
        switch presentation.capitalization {
        case .automatic, .sentences: editor.autocapitalizationType = .sentences
        case .never: editor.autocapitalizationType = .none
        case .words: editor.autocapitalizationType = .words
        case .characters: editor.autocapitalizationType = .allCharacters
        }
        if editor.text != draft {
            editor.text = draft
            editor.selectedRange = .init(location: (draft as NSString).length, length: 0)
        }
        if context.coordinator.focusRequest != focusRequest, isEnabled {
            if editor.becomeFirstResponder() {
                context.coordinator.focusRequest = focusRequest
            }
        }
    }

}
#endif
#endif
