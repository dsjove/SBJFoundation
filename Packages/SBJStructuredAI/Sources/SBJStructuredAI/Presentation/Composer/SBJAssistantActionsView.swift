#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization
@MainActor
public struct SBJAssistantActionsView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    @State private var showsAudit = false
    @State private var showsFeedback = false
    @State private var confirmsReset = false
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        HStack(spacing: 10) {
            if viewModel.options.hasSpeechToggle && viewModel.hasSpeechOutput {
                Button { viewModel.speaksResponses.toggle() } label: {
                    Label(viewModel.speaksResponses ? viewModel.vocabulary.speechOn : viewModel.vocabulary.speechOff).labelStyle(.iconOnly)
                }.accessibility(viewModel.speaksResponses ? viewModel.vocabulary.speechOn : viewModel.vocabulary.speechOff)
            }
            if viewModel.isListening {
                Button(action: viewModel.cancelDictation) { Label(viewModel.vocabulary.cancelDictation).labelStyle(.iconOnly) }
            }
            if viewModel.options.hasFeedbackDialog {
                Button { showsFeedback = true } label: { Label(viewModel.vocabulary.feedback).labelStyle(.iconOnly) }
                    .accessibility(viewModel.vocabulary.feedback)
            }
            if viewModel.options.hasDiagnostics {
                Button { showsAudit = true } label: { Label(viewModel.vocabulary.communicationAudit).labelStyle(.iconOnly) }
                    .accessibility(viewModel.vocabulary.communicationAudit)
            }
            #if !os(watchOS) && !os(tvOS)
            if viewModel.options.hasShareDialog {
                ShareLink(item: viewModel.exportTranscript()) { Label(viewModel.vocabulary.shareTranscript).labelStyle(.iconOnly) }
                    .disabled(viewModel.messages.isEmpty)
                    .accessibility(viewModel.vocabulary.shareTranscript)
            }
            #endif
            if viewModel.options.hasResetButton {
                Button { confirmsReset = true } label: { Label(viewModel.vocabulary.newSession).labelStyle(.iconOnly) }
                    .disabled(!viewModel.canReset)
                    .accessibility(viewModel.vocabulary.newSession)
            }
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $showsFeedback) {
            SBJAssistantFeedbackView(viewModel: viewModel)
        }
        .sheet(isPresented: $showsAudit) {
            SBJAssistantAuditView(audit: viewModel.audit(), vocabulary: viewModel.vocabulary)
        }
        .alert(viewModel.vocabulary.resetConfirmationTitle.title, isPresented: $confirmsReset) {
            Button(viewModel.vocabulary.newSession.title, role: .destructive, action: viewModel.reset)
            Button(role: .cancel) { } label: { Text(viewModel.vocabulary.cancel.title) }
        } message: { Text(viewModel.vocabulary.resetConfirmationMessage.title) }
    }
}
#endif
