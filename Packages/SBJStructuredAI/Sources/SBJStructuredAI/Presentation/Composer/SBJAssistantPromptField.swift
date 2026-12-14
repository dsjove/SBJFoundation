#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization
@MainActor
public struct SBJAssistantPromptField<Root>: View {
    @Bindable private var viewModel: SBJAssistantViewModel<Root>
    @FocusState private var focused: Bool
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        field.disabled(!viewModel.canEdit)
            .accessibility(viewModel.vocabulary.prompt)
            .onChange(of: viewModel.isResponding) { _, responding in
                if !responding && viewModel.canEdit { focused = true }
            }
    }
    @ViewBuilder private var field: some View {
        #if os(watchOS) || os(tvOS)
        TextField(viewModel.vocabulary.prompt.title, text: $viewModel.draft)
            .focused($focused).onSubmit { if viewModel.options.simpleCommands { viewModel.send() } }
        #else
        if viewModel.options.simpleCommands {
            if #available(iOS 18.0, macOS 15.0, macCatalyst 18.0, visionOS 2.0, *) {
                SBJAssistantCommandField(vocabulary: viewModel.vocabulary, draft: $viewModel.draft,
                                         inputFocused: $focused, send: viewModel.send)
                    .textFieldStyle(.roundedBorder)
            } else {
            multilineField.onKeyPress(.return, phases: .down) { press in
                guard press.modifiers.intersection([.shift, .control, .option, .command]).isEmpty else { return .ignored }
                viewModel.send()
                return .handled
            }
            .onSubmit { viewModel.send() }
            }
        } else { multilineField }
        #endif
    }
    #if !os(watchOS) && !os(tvOS)
    private var multilineField: some View {
        TextField(viewModel.vocabulary.prompt.title, text: $viewModel.draft, axis: .vertical)
            .lineLimit(1...5).textFieldStyle(.roundedBorder).focused($focused)
    }
    #endif
}
#endif
