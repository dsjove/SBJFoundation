import Foundation
import SwiftUI
import SBJLocalization

@MainActor
struct SBJAssistantMessageView: View {
    let vocabulary: SBJAssistantVocabulary

    let message: SBJAssistantMessage
    var pendingProposal: SBJStructuralChangeSummary? = nil
    let showsDiagnostics: Bool
    let displayError: (String) -> String

    private var displayedText: String {
        SBJAssistantChangePresentation.messageText(message, pending: pendingProposal)
    }

    private var messageText: Text {
        switch message.speaker {
        case .assistant:
            Text((try? AttributedString(markdown: displayedText)) ?? AttributedString(displayedText))
        case .diagnostic:
            Text(message.text).font(.system(.caption, design: .monospaced))
        case .error:
            Text(displayError(message.text))
        case .user:
            Text(message.text)
        }
    }

    private var bubbleColor: Color {
        switch message.speaker {
        case .user: Color.accentColor.opacity(0.12)
        case .diagnostic: Color.orange.opacity(0.07)
        default: Color.secondary.opacity(0.09)
        }
    }

    var body: some View {
        HStack {
            if message.speaker == .user { Spacer(minLength: 45) }
            VStack(alignment: .leading, spacing: 5) {
                Text(message.speaker.nomenclature(in: vocabulary).title)
                    .font(.caption).bold().foregroundStyle(.secondary)
                if let result = message.executionResult {
                    Text(result).font(.body)
#if !os(watchOS) && !os(tvOS)
                        .textSelection(.enabled)
#endif
                    Text(vocabulary.explanation.title).font(.caption).foregroundStyle(.secondary)
                }
                messageText
#if !os(watchOS) && !os(tvOS)
                    .textSelection(.enabled)
#endif
                if let path = message.keyPath, !path.isEmpty {
                    Text(path.joined(separator: " / "))
                        .font(.caption).foregroundStyle(.secondary)
#if !os(watchOS) && !os(tvOS)
                        .textSelection(.enabled)
#endif
                }
                if showsDiagnostics, let evidence = message.evidence,
                   evidence != message.text, evidence != message.executionResult {
                    Text(vocabulary.documentEvidence.title + ": " + evidence)
                        .font(.caption).italic().foregroundStyle(.secondary)
#if !os(watchOS) && !os(tvOS)
                        .textSelection(.enabled)
#endif
                }
            }
            .padding(12)
            .background(bubbleColor, in: RoundedRectangle(cornerRadius: 12))
            if message.speaker != .user { Spacer(minLength: 45) }
        }
    }
}
