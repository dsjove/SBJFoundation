#if canImport(SwiftUI)
import SwiftUI
@MainActor
public struct SBJAssistantTranscriptView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        if viewModel.messages.isEmpty,
           viewModel.assistant.commandAcknowledgments.isEmpty,
           viewModel.provisionalText?.isEmpty != false,
           !viewModel.isResponding {
            Text(viewModel.vocabulary.emptyDescription.title)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            conversation
        }
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        SBJAssistantMessageView(message: message, vocabulary: viewModel.vocabulary, displayText: viewModel.displayText(for: message))
                    }
                    if !viewModel.assistant.commandAcknowledgments.isEmpty {
                        DisclosureGroup(viewModel.vocabulary.commandAcknowledgments.title) {
                            ForEach(viewModel.assistant.commandAcknowledgments.keys.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
                                if let acknowledgment = viewModel.assistant.commandAcknowledgments[id] {
                                    Text(verbatim: "\(id): " + SBJAssistant<Root>.commandStatus(acknowledgment)).font(.caption)
                                }
                            }
                        }
                    }
                    if let text = viewModel.provisionalText, !text.isEmpty {
                        Text(verbatim: text).foregroundStyle(.secondary)
                        Text(viewModel.vocabulary.provisionalResponse.title).font(.caption).foregroundStyle(.secondary)
                    }
                    if viewModel.isResponding {
                        HStack { ProgressView().controlSize(.small); Text(viewModel.vocabulary.thinking.title).foregroundStyle(.secondary) }
                    }
                    Color.clear.frame(height: 1).id("conversation-end")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .onChange(of: viewModel.messages.last?.id) { _, _ in proxy.scrollTo("conversation-end", anchor: .bottom) }
            .onChange(of: viewModel.provisionalText) { _, _ in proxy.scrollTo("conversation-end", anchor: .bottom) }
            .onChange(of: viewModel.activity) { _, _ in proxy.scrollTo("conversation-end", anchor: .bottom) }
        }
    }
}
#endif
