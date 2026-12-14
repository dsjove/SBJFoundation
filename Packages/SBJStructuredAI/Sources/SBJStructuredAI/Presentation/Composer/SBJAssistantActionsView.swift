#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization
#if !os(watchOS) && !os(tvOS)
import SBJUIVocabulary
#endif

/// Secondary composer controls. Each can be composed independently.
public enum SBJAssistantAction: CaseIterable, Hashable, Sendable {
    case speech, cancelDictation, feedback, audit, share, reset

    @MainActor
    fileprivate func isVisible<Root>(in viewModel: SBJAssistantViewModel<Root>) -> Bool {
        switch self {
        case .speech: viewModel.options.hasSpeechToggle && viewModel.hasSpeechOutput
        case .cancelDictation: viewModel.isListening
        case .feedback: viewModel.options.hasFeedbackDialog
        case .audit: viewModel.options.hasDiagnostics
        case .share:
            #if !os(watchOS) && !os(tvOS)
            viewModel.options.hasShareDialog
            #else
            false
            #endif
        case .reset: viewModel.options.hasResetButton
        }
    }
}

@MainActor
public struct SBJAssistantActionsView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>

    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }

    public var body: some View {
        HStack(spacing: 10) {
            ForEach(SBJAssistantAction.allCases.filter { $0.isVisible(in: viewModel) }, id: \.self) { action in
                SBJAssistantActionView(action, viewModel: viewModel)
            }
        }
    }
}

/// A single vocabulary-driven action, including its own sheet or confirmation.
/// Disabled options and unsupported optional services do not render a control.
@MainActor
public struct SBJAssistantActionView<Root>: View {
    private let action: SBJAssistantAction
    private let viewModel: SBJAssistantViewModel<Root>
    @State private var isPresented = false

    public init(_ action: SBJAssistantAction, viewModel: SBJAssistantViewModel<Root>) {
        self.action = action
        self.viewModel = viewModel
    }

    public var body: some View {
        if action.isVisible(in: viewModel) {
            // Present from a stable container, not from a styled Button.
            switch action {
            case .audit, .feedback:
                sheetControl
            default:
                control.buttonStyle(.borderless)
            }
        }
    }

    private var sheetControl: some View {
        let presentation = $isPresented
        return HStack(spacing: 0) {
            control
        }
        .sheet(isPresented: presentation, onDismiss: {
            #if DEBUG
            print("SBJStructuredAI: \(action) sheet dismissed")
            #endif
        }) {
            switch action {
            case .audit:
                SBJAssistantAuditView(audit: viewModel.audit(), vocabulary: viewModel.vocabulary,
                                      onClose: { presentation.wrappedValue = false },
                                      onReset: viewModel.reset)
            case .feedback:
                SBJAssistantFeedbackView(viewModel: viewModel,
                                         onClose: { presentation.wrappedValue = false })
            default:
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private var control: some View {
        switch action {
        case .speech:
            SBJAssistantSymbolButton(viewModel.speaksResponses ? viewModel.vocabulary.speechOn : viewModel.vocabulary.speechOff) {
                viewModel.speaksResponses.toggle()
            }
        case .cancelDictation:
            SBJAssistantSymbolButton(viewModel.vocabulary.cancelDictation, action: viewModel.cancelDictation)
        case .feedback:
            SBJAssistantSymbolButton(viewModel.vocabulary.feedback) { isPresented = true }
        case .audit:
            SBJAssistantSymbolButton(viewModel.vocabulary.communicationAudit) { isPresented = true }
        case .share:
            #if !os(watchOS) && !os(tvOS)
            ShareLink(item: viewModel.exportTranscript()) { Label(viewModel.vocabulary.shareTranscript).labelStyle(.iconOnly) }
                .disabled(viewModel.messages.isEmpty)
                .accessibility(viewModel.vocabulary.shareTranscript)
            #else
            EmptyView()
            #endif
        case .reset:
            SBJAssistantSymbolButton(viewModel.vocabulary.newSession) { isPresented = true }
                .disabled(!viewModel.canReset)
                .alert(viewModel.vocabulary.resetConfirmationTitle.title, isPresented: $isPresented) {
                    Button(viewModel.vocabulary.newSession.title, role: .destructive, action: viewModel.reset)
                    Button(role: .cancel) { } label: { Text(viewModel.vocabulary.cancel.title) }
                } message: { Text(viewModel.vocabulary.resetConfirmationMessage.title) }
        }
    }
}
/// Shared symbol actions use vocabulary geometry where the package is available.
/// Retain standard SwiftUI controls on the remaining compilation targets.
@MainActor
struct SBJAssistantSymbolButton: View {
    private let nomenclature: SBJNomenclature
    private let action: () -> Void

    init(_ nomenclature: SBJNomenclature, action: @escaping () -> Void) {
        self.nomenclature = nomenclature
        self.action = action
    }

    var body: some View {
        #if !os(watchOS) && !os(tvOS)
        SBJSymbolButton(nomenclature, action: action)
        #else
        Button(action: action) { Label(nomenclature).labelStyle(.iconOnly) }
            .accessibility(nomenclature)
            .buttonStyle(.borderless)
        #endif
    }
}
#endif
