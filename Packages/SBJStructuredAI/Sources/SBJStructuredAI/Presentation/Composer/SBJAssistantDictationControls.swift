#if canImport(SwiftUI) && !os(watchOS) && !os(tvOS)
import SwiftUI
import SBJLocalization
import SBJUIVocabulary

/// Dictation-only controls for expanded composition, independent of Send.
@MainActor
public struct SBJAssistantDictationControls<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>

    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }

    public var body: some View {
        if viewModel.options.hasMicrophoneToggle && viewModel.hasSpeechInput {
            HStack(spacing: 4) {
                switch viewModel.dictationState {
                case .idle:
                    SBJSymbolButton(viewModel.vocabulary.microphone, action: viewModel.startDictation)
                        .disabled(!viewModel.canListen)
                case .starting:
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(viewModel.vocabulary.startingDictation.title)
                case .recording:
                    SBJSymbolButton(viewModel.vocabulary.finishDictation, action: viewModel.finishDictation)
                case .finishing:
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(viewModel.vocabulary.finishingDictation.title)
                }
                if viewModel.isListening {
                    SBJSymbolButton(viewModel.vocabulary.cancelDictation, action: viewModel.cancelDictation)
                }
            }
        }
    }
}
#endif
