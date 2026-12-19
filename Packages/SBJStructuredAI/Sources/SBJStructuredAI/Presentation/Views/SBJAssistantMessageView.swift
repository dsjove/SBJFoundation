#if canImport(SwiftUI)
import SwiftUI
import Foundation

@MainActor
public struct SBJAssistantMessageView: View {
    private let message: SBJAssistantMessage
    private let displayText: String
    private let vocabulary: SBJAssistantVocabulary
    public init(message: SBJAssistantMessage, vocabulary: SBJAssistantVocabulary = .init(), displayText: String? = nil) {
        self.message = message
        self.displayText = displayText ?? message.text
        self.vocabulary = vocabulary
    }

    public var body: some View {
        HStack(alignment: .top) {
            if message.role == .user { Spacer(minLength: 45) }
            VStack(alignment: .leading, spacing: 5) {
                if message.role == .user {
                    Text(vocabulary.speakerUser.title).font(.caption).bold().foregroundStyle(.secondary)
                } else if message.role == .status {
                    Text(vocabulary.speakerStatus.title).font(.caption).bold().foregroundStyle(.secondary)
                } else if message.role == .error {
                    Text(vocabulary.speakerError.title).font(.caption).bold().foregroundStyle(.secondary)
                } else {
                    Text(vocabulary.speakerAssistant.title).font(.caption).bold().foregroundStyle(.secondary)
                }
                messageText
                    .font(message.role == .status ? .callout : .body)
                #if !os(watchOS) && !os(tvOS)
                    .textSelection(.enabled)
                #endif
            }
            .padding(12)
            .background(message.role == .user ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.09),
                        in: RoundedRectangle(cornerRadius: 12))
            if message.role != .user { Spacer(minLength: 45) }
        }
    }

    private var messageText: Text {
        if message.role != .assistant { return Text(verbatim: displayText) }
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return Text((try? AttributedString(markdown: displayText, options: options)) ?? AttributedString(displayText))
    }
}
#endif
