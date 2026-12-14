#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization

@MainActor
public struct SBJAssistantSendButton<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>

    public init(viewModel: SBJAssistantViewModel<Root>) {
        self.viewModel = viewModel
    }

    private var nomenclature: SBJNomenclature {
        if viewModel.isResponding {
            return viewModel.vocabulary.stop
        }
        if viewModel.isListening { return viewModel.vocabulary.finishDictation }
        if !viewModel.canSend && viewModel.options.hasMicrophoneToggle && viewModel.hasSpeechInput { return viewModel.vocabulary.microphone }
        return viewModel.vocabulary.send
    }

    private func performAction() {
        if viewModel.isResponding {
            viewModel.stop()
        } else if viewModel.isListening {
            viewModel.finishDictation()
        } else if !viewModel.canSend && viewModel.options.hasMicrophoneToggle {
            viewModel.startDictation()
        } else {
            viewModel.send()
        }
    }

    public var body: some View {
        Button {
            performAction()
        } label: {
            Label<Text, Image>(nomenclature)
                .labelStyle(.iconOnly)
                .font(.title2)
        }
        .buttonStyle(.plain)
        .accessibility(nomenclature)
        .disabled(!viewModel.isResponding && !viewModel.canSend && !viewModel.isListening && !(viewModel.options.hasMicrophoneToggle && viewModel.canListen))
    }
}
#endif
