import SwiftUI
import SBJLocalization

@MainActor
struct SBJAssistantTranscriptView: View {
    let vocabulary: SBJAssistantVocabulary

    let messages: [SBJAssistantMessage]
    let pendingProposal: SBJStructuralChangeSummary?
    let diagnostics: [String]
    let audit: [SBJAssistantAuditTurn]
    let showsDiagnostics: Bool
    let canPrintInstructions: Bool
    let printInstructions: () -> Void
    let shortcuts: [SBJAssistantShortcut]
    let isActive: Bool
    let isResponding: Bool
    let displayError: (String) -> String
    let selectShortcut: (SBJAssistantShortcut) -> Void
    let stop: () -> Void

    var body: some View {
        ScrollViewReader { scroll in
            GeometryReader { viewport in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if messages.isEmpty {
                            ContentUnavailableView {
                                Label(vocabulary.emptyTitle)
                            } description: {
                                Text(vocabulary.emptyDescription.title)
                            }
                            .frame(maxWidth: .infinity, minHeight: max(0, viewport.size.height - 32))
                        }
                        ForEach(messages) { message in
                            SBJAssistantMessageView(vocabulary: vocabulary, message: message, pendingProposal: message.id == messages.last?.id ? pendingProposal : nil, showsDiagnostics: showsDiagnostics, displayError: displayError).id(message.id)
                        }
                        if showsDiagnostics && (!diagnostics.isEmpty || !audit.isEmpty || canPrintInstructions) {
                            SBJAssistantDiagnosticsView(vocabulary: vocabulary, lines: diagnostics, audit: audit, isResponding: isResponding,
                                                        canPrintInstructions: canPrintInstructions,
                                                        printInstructions: printInstructions)
                        }
                        if !shortcuts.isEmpty {
                            SBJAssistantShortcutsView(shortcuts: shortcuts, isEnabled: isActive && !isResponding, selectShortcut: selectShortcut)
                        }
                        if isResponding {
                            HStack {
                                ProgressView(vocabulary.thinking.title)
                                Spacer()
                                Button(vocabulary.stop.title) { stop() }
                                    .accessibility(vocabulary.stop)
                                    .buttonStyle(.bordered)
                            }.id("responding")
                        }
                    }
                    .padding(16)
                }
            }
            .onChange(of: messages.count) { _, _ in
                if let id = messages.last?.id {
                    withAnimation { scroll.scrollTo(id, anchor: .bottom) }
                }
            }
            .onChange(of: isResponding) { _, responding in
                if responding { withAnimation { scroll.scrollTo("responding", anchor: .bottom) } }
            }

        }
    }
}
