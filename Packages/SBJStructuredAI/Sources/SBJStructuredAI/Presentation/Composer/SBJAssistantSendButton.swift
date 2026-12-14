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
        switch viewModel.primaryAction {
        case .stop: viewModel.vocabulary.stop
        case .dictate: viewModel.vocabulary.microphone
        case .startingDictation: viewModel.vocabulary.startingDictation
        case .finishDictation: viewModel.vocabulary.finishDictation
        case .finishingDictation: viewModel.vocabulary.finishingDictation
        case .send: viewModel.vocabulary.send
        }
    }

    public var body: some View {
        Button(action: viewModel.performPrimaryAction) {
            Label<Text, Image>(nomenclature)
                .labelStyle(.iconOnly)
                .font(.title2)
        }
        .buttonStyle(.plain)
        .accessibility(nomenclature)
        .disabled(!viewModel.canPerformPrimaryAction)
    }
}
#endif
