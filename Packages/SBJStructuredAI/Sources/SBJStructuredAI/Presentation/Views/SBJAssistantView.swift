#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization

/// Default composition, without a title or toolbar. The host owns surrounding navigation.
@MainActor
public struct SBJAssistantView<Root>: View {
    private let suppliedViewModel: SBJAssistantViewModel<Root>?
    @State private var ownedViewModel: SBJAssistantViewModel<Root>
    private var viewModel: SBJAssistantViewModel<Root> { suppliedViewModel ?? ownedViewModel }

    public init(viewModel: SBJAssistantViewModel<Root>) {
        suppliedViewModel = viewModel
        _ownedViewModel = State(initialValue: viewModel)
    }

    public init(assistant: SBJAssistant<Root>, options: SBJAssistantViewOptions = .init(),
                vocabulary: SBJAssistantVocabulary = .init(),
                speechInput: (any SBJSpeechInput)? = nil, speechOutput: (any SBJSpeechOutput)? = nil,
                displayError: @escaping @MainActor (String) -> String = { $0 }) {
        suppliedViewModel = nil
        _ownedViewModel = State(initialValue: .init(assistant: assistant, options: options, vocabulary: vocabulary,
                                                   speechInput: speechInput, speechOutput: speechOutput, displayError: displayError))
    }

    public var body: some View {
        VStack(spacing: 0) {
            SBJAssistantTranscriptView(viewModel: viewModel)
            if let error = viewModel.error {
                HStack(alignment: .top) {
                    Text(verbatim: error).font(.callout)
                    Spacer()
                    Button(action: viewModel.clearError) { Label(viewModel.vocabulary.dismissError).labelStyle(.iconOnly) }
                }.padding()
            }
            SBJAssistantMutationReviewView(viewModel: viewModel)
            SBJAssistantAvailabilityView(viewModel: viewModel)
            Divider()
            SBJAssistantComposer(viewModel: viewModel)
        }
        .onDisappear {
            viewModel.cancelDictation()
            viewModel.stopSpeaking()
        }
        .task {
            var previous: SBJAIAvailability?
            while !Task.isCancelled {
                viewModel.refreshAvailability()
                let next = viewModel.availability
                if next == .ready && previous != .ready && viewModel.activity == .idle {
                    await viewModel.prepare()
                }
                previous = next
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }
}
#endif
