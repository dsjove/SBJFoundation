#if canImport(SwiftUI)
import SwiftUI
@MainActor
public struct SBJAssistantComposer<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            SBJAssistantActionsView(viewModel: viewModel)
            if viewModel.options.allowsTextInput { SBJAssistantPromptField(viewModel: viewModel) }
            else if !viewModel.draft.isEmpty {
                Text(verbatim: viewModel.draft).frame(maxWidth: .infinity, alignment: .leading)
                Button(action: { viewModel.draft = "" }) { Image(systemName: "xmark.circle") }
                    .accessibilityLabel(viewModel.vocabulary.clearDraft.title)
            } else { Spacer(minLength: 0) }
            SBJAssistantSendButton(viewModel: viewModel)
        }.padding()
    }
}
#endif
