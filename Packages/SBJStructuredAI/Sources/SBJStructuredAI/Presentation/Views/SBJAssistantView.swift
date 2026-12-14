#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization

/// Default composition, without a title or toolbar. The host owns surrounding navigation.
@MainActor
public struct SBJAssistantView<Root>: View {
    private enum Source {
        case supplied(SBJAssistantViewModel<Root>)
        case owned(SBJAssistantViewModel<Root>)
        case session(SBJAssistantSession<Root>, SBJAssistantSession<Root>.Acquire)
    }

    private let source: Source

    public init(viewModel: SBJAssistantViewModel<Root>) {
        source = .supplied(viewModel)
    }

    public init(assistant: SBJAssistant<Root>, options: SBJAssistantViewOptions = .init(),
                vocabulary: SBJAssistantVocabulary = .init(),
                speechInput: (any SBJSpeechInput)? = nil, speechOutput: (any SBJSpeechOutput)? = nil,
                displayError: @escaping @MainActor (String) -> String = { $0 }) {
        source = .owned(.init(assistant: assistant, options: options, vocabulary: vocabulary,
                              speechInput: speechInput, speechOutput: speechOutput, displayError: displayError))
    }

    /// Use a retained session when the application must acquire its model asynchronously.
    public init(session: SBJAssistantSession<Root>, acquire: @escaping SBJAssistantSession<Root>.Acquire) {
        source = .session(session, acquire)
    }

    public var body: some View {
        switch source {
        case .supplied(let manager):
            SBJAssistantComposition(viewModel: manager).sbjAssistantLifecycle(viewModel: manager)
        case .owned(let manager):
            SBJOwnedAssistantComposition(viewModel: manager).id(ObjectIdentifier(manager.assistant))
        case .session(let session, let acquire):
            SBJAssistantSessionView(session: session, acquire: acquire) { manager in
                SBJAssistantComposition(viewModel: manager)
            }
        }
    }
}

@MainActor
private struct SBJOwnedAssistantComposition<Root>: View {
    @State private var viewModel: SBJAssistantViewModel<Root>

    init(viewModel: SBJAssistantViewModel<Root>) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        SBJAssistantComposition(viewModel: viewModel).sbjAssistantLifecycle(viewModel: viewModel)
    }
}

@MainActor
private struct SBJAssistantComposition<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>

    init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }

    var body: some View {
        VStack(spacing: 0) {
            SBJAssistantTranscriptView(viewModel: viewModel)
            SBJAssistantMutationReviewView(viewModel: viewModel)
            SBJAssistantAvailabilityView(viewModel: viewModel)
            Divider()
            SBJAssistantComposer(viewModel: viewModel)
        }
    }
}

public extension View {
    /// Attach once to the root of a custom assistant composition.
    @MainActor
    func sbjAssistantLifecycle<Root>(viewModel: SBJAssistantViewModel<Root>) -> some View {
        modifier(SBJAssistantLifecycleModifier(viewModel: viewModel))
    }
}

@MainActor
private struct SBJAssistantLifecycleModifier<Root>: ViewModifier {
    private let viewModel: SBJAssistantViewModel<Root>

    init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }

    func body(content: Content) -> some View {
        content
            .task { await viewModel.monitorAvailability() }
            .onDisappear { viewModel.endPresentation() }
            .id(ObjectIdentifier(viewModel))
    }
}
#endif
