import SwiftUI
import SBJLocalization

@MainActor
struct SBJAssistantComposer<Accessory: View>: View {
    let vocabulary: SBJAssistantVocabulary

    @Bindable var draft: SBJAssistantDraft
    let inputFocused: FocusState<Bool>.Binding
    let speech: SBJAssistantSpeechController
    let options: SBJAssistantViewOptions
    let showFeedback: () -> Void
    let transcript: String
    let canShare: Bool
    let canEdit: Bool
    let canStartNewSession: Bool
    let startNewSession: () -> Void
    let inputAccessory: Accessory
    let send: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                leadingActions
                if options.hasResetButton { newSessionButton }
                promptField
                inputAccessory
#if canImport(Speech) && canImport(AVFoundation) && !os(watchOS) && !os(tvOS)
                if options.hasMicrophoneToggle { microphoneButton }
                if options.hasSpeechToggle { speechButton }
#endif
                sendButton
            }
            .padding()
        }
    }

    private var newSessionButton: some View {
        Button(action: startNewSession) {
            Label(vocabulary.newSession)
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color.red)
        .accessibility(vocabulary.newSession)
#if os(macOS) || targetEnvironment(macCatalyst)
        .help(vocabulary.newSession.summary ?? vocabulary.newSession.title)
#endif
        .disabled(!canStartNewSession)
    }

    private var promptField: some View {
        textField
            .accessibility(vocabulary.prompt)
#if !os(tvOS) && !os(watchOS)
            .textFieldStyle(.roundedBorder)
#endif
            .disabled(!canEdit)
    }

    @ViewBuilder
    private var textField: some View {
        if options.simpleCommands {
#if os(watchOS) || os(tvOS)
            TextField(vocabulary.prompt.title, text: $draft.text)
                .focused(inputFocused)
                .onSubmit(send)
#else
            if #available(iOS 18.0, macOS 15.0, macCatalyst 18.0, visionOS 2.0, *) {
                SBJAssistantCommandField(vocabulary: vocabulary, draft: $draft.text, inputFocused: inputFocused, send: send)
            } else {
                multilineField
                    .onKeyPress(.return, phases: .down) { press in
                        guard press.modifiers.intersection([.shift, .control, .option, .command]).isEmpty else { return .ignored }
                        send()
                        return .handled
                    }
                    .onSubmit(send)
            }
#endif
        } else {
            multilineField
        }
    }

    private var multilineField: some View {
        TextField(vocabulary.prompt.title, text: $draft.text, axis: .vertical)
            .lineLimit(1...5)
            .focused(inputFocused)
    }

    @ViewBuilder
    private var leadingActions: some View {
        if options.hasFeedbackDialog {
            Button(action: showFeedback) {
                Label(vocabulary.feedback)
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .accessibility(vocabulary.feedback)
        }
#if !os(tvOS)
        if options.hasShareDialog {
            ShareLink(item: transcript, subject: Text(vocabulary.shareSubject.title),
                      message: Text(vocabulary.shareMessage.title)) {
                Label(vocabulary.shareTranscript)
                    .labelStyle(.iconOnly)
            }
            .disabled(!canShare)
            .buttonStyle(.borderless)
            .accessibility(vocabulary.shareTranscript)
        }
#endif
    }

#if canImport(Speech) && canImport(AVFoundation) && !os(watchOS) && !os(tvOS)
    private var microphoneButton: some View {
        Button {
            if speech.isListening || speech.isStarting { speech.stop() }
            else { Task { await speech.start(vocabulary: vocabulary) } }
        } label: {
            Label((speech.isListening || speech.isStarting) ? vocabulary.stopDictation : vocabulary.startDictation)
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .accessibility((speech.isListening || speech.isStarting) ? vocabulary.stopDictation : vocabulary.startDictation)
        .disabled(!canEdit)
    }

    private var speechButton: some View {
        Button {
            speech.speaksResponses.toggle()
        } label: {
            Label(speech.speaksResponses ? vocabulary.speakResponsesEnabled : vocabulary.speakResponses)
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .accessibility(speech.speaksResponses ? vocabulary.speakResponsesEnabled : vocabulary.speakResponses)
        .accessibilityAddTraits(speech.speaksResponses ? .isSelected : [])
    }
#endif

    private var canSend: Bool {
        canEdit && !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var sendButton: some View {
        Button(action: send) {
            Label(vocabulary.send)
                .labelStyle(.iconOnly)
                .font(.title2)
        }
        .buttonStyle(.plain)
        .accessibility(vocabulary.send)
#if !os(tvOS) && !os(watchOS)
        // A native Return shortcut also covers platforms where the multiline
        // text field does not deliver onSubmit (notably Mac Catalyst).
        .keyboardShortcut(options.simpleCommands && inputFocused.wrappedValue ? .defaultAction : nil)
#endif
        .disabled(!canSend)
    }
}
