import Foundation
import SwiftUI
import SBJLocalization

/// Generic SwiftUI presentation for an assistant conversation.
/// The view knows only its presentation protocol and never saves a document.
/// Header and input accessory slots support
/// application-specific controls. Feedback presentation is owned by this view.
@MainActor
public struct SBJAssistantView<Header: View, InputAccessory: View>: View {
    public let assistant: any SBJAssistantPresenting
    @State private var draft = SBJAssistantDraft()
    private let vocabulary: SBJAssistantVocabulary
    private let options: SBJAssistantViewOptions
    private let header: Header
    private let inputAccessory: InputAccessory
    @FocusState private var inputFocused: Bool
    @State private var availability: SBJAssistantState
    @State private var speech = SBJAssistantSpeechController()
    @State private var showFeedback = false
    @State private var showResetConfirmation = false

    public init(
        assistant: any SBJAssistantPresenting,
        options: SBJAssistantViewOptions = .init(),
        vocabulary: SBJAssistantVocabulary = .init(),
        @ViewBuilder header: () -> Header,
        @ViewBuilder inputAccessory: () -> InputAccessory
    ) {
        self.assistant = assistant
        _availability = State(initialValue: assistant.availabilityState)
        self.options = options
        self.vocabulary = vocabulary
        self.header = header()
        self.inputAccessory = inputAccessory()
    }

    private var canSend: Bool {
        availability.canChat && assistant.isActive && assistant.canSubmit && !assistant.isResponding &&
        !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canReset: Bool {
        options.hasResetButton && availability.canChat && assistant.availabilityState.canChat &&
        assistant.isActive && !assistant.isCommitting
    }

    public var body: some View {
        Group {
            if availability.canChat {
                chatBody
            } else {
                VStack(spacing: 0) {
                    SBJAssistantAvailabilityView(state: availability,
                                                 providerName: assistant.availabilityProviderName,
                                                 message: assistant.availabilityMessage(for: availability), vocabulary: vocabulary)
                    commandStatus
                }
            }
        }
        .frame(minWidth: 320, minHeight: 300)
        .sheet(isPresented: $showFeedback) {
            SBJAssistantFeedbackView(
                feedback: assistant.feedback,
                turnID: assistant.currentTurnID,
                revision: assistant.feedbackRevision,
                vocabulary: vocabulary
            )
        }
        .alert(vocabulary.resetConfirmationTitle.title, isPresented: $showResetConfirmation) {
            Button(vocabulary.reject.title, role: .cancel) { }
            Button(vocabulary.newSession.title, role: .destructive) { startNewSession() }
        } message: {
            Text(vocabulary.resetConfirmationMessage.title)
        }
        .onChange(of: canReset) { _, enabled in
            if !enabled { showResetConfirmation = false }
        }
        .onChange(of: options.hasFeedbackDialog) { _, enabled in
            if !enabled { showFeedback = false }
        }
        .task {
            while !Task.isCancelled {
                let next = assistant.availabilityState
                if next != availability {
                    if !next.canChat {
                        assistant.stop()
                        speech.reset()
                    }
                    availability = next
                }
                do { try await Task.sleep(for: .seconds(1)) }
                catch { return }
            }
        }
    }

    private var chatBody: some View {
        VStack(spacing: 0) {
            header
            SBJAssistantTranscriptView(vocabulary: vocabulary, messages: assistant.messages,
                                       pendingProposal: assistant.pendingProposal,
                                       diagnostics: options.hasDiagnostics ? assistant.frameworkDiagnostics : [],
                                       audit: options.hasDiagnostics ? assistant.communicationAudit : [],
                                       showsDiagnostics: options.hasDiagnostics,
                                       canPrintInstructions: assistant.canPrintInstructions,
                                       printInstructions: assistant.printInstructions,
                                       shortcuts: assistant.shortcuts,
                                       isActive: assistant.isActive,
                                       isResponding: assistant.isResponding,
                                       displayError: assistant.displayError,
                                       selectShortcut: assistant.selectShortcut,
                                       stop: assistant.stop)
            if let proposal = assistant.pendingProposal {
                approvalView(proposal)
            }
            commandStatus
            if assistant.isCommitting { ProgressView() }
            Divider()
            SBJAssistantComposer(vocabulary: vocabulary, draft: draft, inputFocused: $inputFocused, speech: speech,
                                 options: options,
                                 showFeedback: { showFeedback = true },
                                 transcript: options.hasShareDialog ? assistant.exportText(vocabulary: vocabulary) : "",
                                 canShare: options.hasShareDialog && (!assistant.messages.isEmpty || !assistant.communicationAudit.isEmpty || !assistant.frameworkDiagnostics.isEmpty),
                                 canEdit: assistant.isActive && assistant.canSubmit && !assistant.isResponding,
                                 canStartNewSession: canReset,
                                 startNewSession: { if canReset { showResetConfirmation = true } },
                                 inputAccessory: inputAccessory,
                                 send: send)
        }
        .onChange(of: assistant.isActive) { _, active in
            if !active {
                inputFocused = false
                speech.reset()
            }
        }
        .onChange(of: assistant.isResponding) { _, responding in
            if responding { speech.stop() }
        }
        .onChange(of: speech.errorMessage) { _, error in
            guard let error, options.hasMicrophoneToggle else { return }
            assistant.reportError(error)
            speech.clearError()
        }
        .onChange(of: speech.transcript) { _, transcript in
            if !transcript.isEmpty { draft.text = transcript }
        }
        .onChange(of: assistant.messages.count) { _, _ in
            guard let message = assistant.messages.last else { return }
            if message.speaker == .assistant { speech.speak(SBJAssistantChangePresentation.messageText(message, pending: assistant.pendingProposal)) }
            if message.speaker == .error { speech.speak(assistant.displayError(message.text)) }
        }
    }

    private func startNewSession() {
        guard canReset else { return }
        speech.reset()
        draft.text = ""
        showFeedback = false
        assistant.startNewSession()
        inputFocused = assistant.canSubmit
    }

    @ViewBuilder
    private var commandStatus: some View {
        if let commands = assistant.commands {
            SBJAICommandStatusView(vocabulary: vocabulary, execution: commands, reviewOwner: assistant.currentTurnID,
                canDispatch: availability.canChat && assistant.isActive && !assistant.isResponding && !assistant.isCommitting && assistant.pendingProposal == nil,
                displayError: assistant.displayError)
        }
    }

    private func approvalView(_ proposal: SBJStructuralChangeSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(vocabulary.approveTitle)
                .font(.headline)
            SBJAssistantChangeReviewView(vocabulary: vocabulary, proposal: proposal)
            HStack(spacing: 10) {
                Spacer()
                Button(vocabulary.reject.title, role: .cancel) { assistant.reject() }
                    .accessibility(vocabulary.reject)
                    .buttonStyle(.bordered)
                    .disabled(assistant.isCommitting)
                Button(vocabulary.approve.title) { assistant.approve() }
                    .accessibility(vocabulary.approve)
                    .buttonStyle(.borderedProminent)
                    .disabled(!assistant.isActive || !assistant.canApprove || assistant.isCommitting)
            }
            if !assistant.canApprove {
                Text(vocabulary.readOnly.title).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func send() {
        guard canSend else { return }
        let text = draft.text
        assistant.submit(text)
        draft.text = ""
    }
}

/// No host-provided header or accessory is required for basic conversations.
public extension SBJAssistantView where Header == EmptyView, InputAccessory == EmptyView {
    init(assistant: any SBJAssistantPresenting, options: SBJAssistantViewOptions = .init(), vocabulary: SBJAssistantVocabulary = .init()) {
        self.init(assistant: assistant, options: options, vocabulary: vocabulary) {
            EmptyView()
        } inputAccessory: {
            EmptyView()
        }
    }
}
