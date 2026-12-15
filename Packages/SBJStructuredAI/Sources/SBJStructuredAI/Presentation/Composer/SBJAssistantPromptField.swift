#if canImport(SwiftUI) && !os(watchOS) && !os(tvOS)
import SwiftUI
import SBJLocalization
import SBJUIVocabulary

@MainActor
public struct SBJAssistantPromptField<Root>: View {
    @Bindable private var viewModel: SBJAssistantViewModel<Root>
    @State private var focusRequest = 0

    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }

    private var submitAction: (() -> Void)? {
        guard viewModel.options.simpleCommands else { return nil }
        return { viewModel.send() }
    }

    private var field: PlaceholderMultilineTextField<Text> {
        PlaceholderMultilineTextField<Text>(
            { Text(viewModel.vocabulary.prompt.title) },
            text: $viewModel.draft,
            visibleLines: viewModel.options.simpleCommands ? 1 : 2,
            isTextEditable: viewModel.canEdit,
            focusRequest: focusRequest,
            onSubmit: submitAction,
            onSheetDismiss: {
                if viewModel.isListening { viewModel.cancelDictation() }
            },
            sheetAccessories: {
                SBJAssistantDictationControls<Root>(viewModel: viewModel)
            }
        )
    }

    public var body: some View {
        HStack(spacing: 4) {
            field
            VStack(spacing: 2) {
                SBJAssistantSymbolButton(viewModel.vocabulary.previousPrompt) {
                    viewModel.recallPreviousPrompt()
                    focusRequest += 1
                }.disabled(!viewModel.canRecallPreviousPrompt)
                SBJAssistantSymbolButton(viewModel.vocabulary.nextPrompt) {
                    viewModel.recallNextPrompt()
                    focusRequest += 1
                }.disabled(!viewModel.canRecallNextPrompt)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibility(viewModel.vocabulary.prompt)
        .onChange(of: viewModel.isResponding) { _, responding in
            if !responding && viewModel.canEdit { focusRequest += 1 }
        }
        .onChange(of: viewModel.isListening) { _, listening in
            if !listening && viewModel.canEdit { focusRequest += 1 }
        }
    }
}
#endif
