#if canImport(SwiftUI)
import SwiftUI
import Foundation
import SBJLocalization
@MainActor
public struct SBJAssistantTranscriptView<Root>: View {
    @State private var query = ""
    @State private var showsSearch = false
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
                .onAppear { query = ""; showsSearch = false }
        } else {
            VStack(spacing: 0) {
                #if !os(watchOS) && !os(tvOS)
                if viewModel.options.hasSearch, !viewModel.messages.isEmpty {
                    HStack {
                        if showsSearch {
                            TextField(viewModel.vocabulary.searchConversation.title, text: $query)
                                .textFieldStyle(.roundedBorder)
                        }
                        Spacer(minLength: 0)
                        SBJAssistantSymbolButton(viewModel.vocabulary.searchConversation) {
                            showsSearch.toggle()
                            if !showsSearch { query = "" }
                        }
                    }.padding(.horizontal)
                }
                #endif
                conversation
            }
        }
    }

    private var effectiveQuery: String { viewModel.options.hasSearch ? query : "" }

    private var isSearching: Bool { !effectiveQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    let matches = viewModel.matchingMessages(effectiveQuery)
                    if isSearching && matches.isEmpty {
                        Text(viewModel.vocabulary.noSearchResults.title).foregroundStyle(.secondary)
                    }
                    ForEach(matches) { message in
                        SBJAssistantMessageView(message: message, vocabulary: viewModel.vocabulary, displayText: viewModel.displayText(for: message)).id(message.id)
                    }
                    if !isSearching && !viewModel.assistant.commandAcknowledgments.isEmpty {
                        DisclosureGroup(viewModel.vocabulary.commandAcknowledgments.title) {
                            ForEach(viewModel.assistant.commandAcknowledgments.keys.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
                                if let acknowledgment = viewModel.assistant.commandAcknowledgments[id] {
                                    Text(verbatim: "\(id): " + SBJAssistant<Root>.commandStatus(acknowledgment)).font(.caption)
                                }
                            }
                        }
                    }
                    if !isSearching, let text = viewModel.provisionalText, !text.isEmpty {
                        Text(verbatim: text).foregroundStyle(.secondary)
                        Text(viewModel.vocabulary.provisionalResponse.title).font(.caption).foregroundStyle(.secondary)
                    }
                    if !isSearching && viewModel.isResponding {
                        HStack { ProgressView().controlSize(.small); Text(viewModel.vocabulary.thinking.title).foregroundStyle(.secondary) }
                    }
                    Color.clear.frame(height: 1).id("conversation-end")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .onChange(of: viewModel.messages.last?.id, initial: true) { _, _ in if !isSearching { proxy.scrollTo("conversation-end", anchor: .bottom) } }
            .onChange(of: viewModel.provisionalText) { _, _ in if !isSearching { proxy.scrollTo("conversation-end", anchor: .bottom) } }
            .onChange(of: effectiveQuery) { _, _ in
                if isSearching, let first = viewModel.matchingMessages(effectiveQuery).first { proxy.scrollTo(first.id, anchor: .top) }
                else if !isSearching { proxy.scrollTo("conversation-end", anchor: .bottom) }
            }
            .onChange(of: viewModel.activity) { _, _ in if !isSearching { proxy.scrollTo("conversation-end", anchor: .bottom) } }
        }
    }
}
#endif
