#if DEBUG && canImport(SwiftUI) && os(macOS)
import SwiftUI
import SBJStructuredAI

@MainActor
private struct AssistantPlayground: View {
    @State private var session = SBJAssistantSession<Void>(
        options: .init(hasSpeechToggle: true, hasMicrophoneToggle: true, hasDiagnostics: true, hasShareDialog: true, hasFeedbackDialog: true, hasResetButton: true)
    )

    var body: some View {
        SBJAssistantView(session: session) {
            SBJAssistant<Void>(host: .init(), configuration: .init(model: .system))
        }
        .frame(minWidth: 420, minHeight: 500)
    }
}

#Preview("System Assistant") {
    AssistantPlayground()
}
#endif
