#if DEBUG && canImport(SwiftUI) && os(macOS)
import SwiftUI
import SBJStructuredAI

@MainActor
private struct AssistantPlayground: View {
    @State private var viewModel = SBJAssistantViewModel(
        assistant: SBJAssistant<Void>(host: .init(), configuration: .init(model: .system)),
        options: .init(hasSpeechToggle: true, hasMicrophoneToggle: true, hasDiagnostics: true, hasShareDialog: true, hasFeedbackDialog: true, hasResetButton: true)
    )

    var body: some View {
        SBJAssistantView(viewModel: viewModel)
            .frame(minWidth: 420, minHeight: 500)
    }
}

#Preview("System Assistant") {
    AssistantPlayground()
}
#endif
