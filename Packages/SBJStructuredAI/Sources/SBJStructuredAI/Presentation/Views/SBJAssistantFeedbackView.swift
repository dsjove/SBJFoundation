#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization

@MainActor
public struct SBJAssistantFeedbackView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    private let onClose: (@MainActor () -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var showsDiagnosticRecords = false

    public init(viewModel: SBJAssistantViewModel<Root>, onClose: (@MainActor () -> Void)? = nil) {
        self.viewModel = viewModel
        self.onClose = onClose
    }

    private var vocabulary: SBJAssistantVocabulary { viewModel.vocabulary }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(vocabulary.feedback.title).font(.headline)
                Spacer()
                Button(vocabulary.done.title) {
                    #if DEBUG
                    print("SBJStructuredAI: feedback close invoked (explicit callback: \(onClose != nil))")
                    #endif
                    if let onClose { onClose() } else { dismiss() }
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("SBJAssistantFeedback.Done")
            }
            .padding()
            Divider()
            Form {
                Section(vocabulary.feedbackRate.title) {
                    if let message = viewModel.feedbackTarget {
                        Text(vocabulary.feedbackTarget.title).font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: viewModel.displayText(for: message)).lineLimit(5)
                        if let rating = viewModel.feedback.last(where: { $0.messageID == message.id }) {
                            Label(vocabulary.feedbackRecorded)
                            Text(title(rating.category))
                        }
                        ForEach(SBJAssistantFeedback.Category.allCases, id: \.self) { category in
                            Button(title(category)) {
                                viewModel.recordFeedback(category, messageID: message.id)
                            }
                        }
                    } else {
                        Text(vocabulary.feedbackUnavailable.title).foregroundStyle(.secondary)
                    }
                    Text(vocabulary.feedbackPrivacy.title).font(.caption).foregroundStyle(.secondary)
                }
                if !viewModel.feedback.isEmpty {
                    Section(vocabulary.feedbackSaved.title) {
                        Text(viewModel.feedback.count, format: .number)
                        #if !os(watchOS) && !os(tvOS)
                        ShareLink(item: viewModel.exportFeedback()) { Label(vocabulary.shareFeedback) }
                        #endif
                        Button(vocabulary.feedbackDelete.title, role: .destructive, action: viewModel.deleteFeedback)
                    }
                }
                Section(vocabulary.diagnosticsSection.title) {
                    Toggle(vocabulary.collectDiagnostics.title, isOn: Binding(
                        get: { viewModel.diagnostics.isEnabled }, set: { viewModel.diagnostics.isEnabled = $0 }))
                        .accessibility(vocabulary.collectDiagnostics)
                    Text(vocabulary.diagnosticsPrivacy.title).font(.caption).foregroundStyle(.secondary)
                    if viewModel.diagnostics.isEnabled {
                        if viewModel.diagnostics.events.isEmpty {
                            Text(vocabulary.diagnosticsEmpty.title).foregroundStyle(.secondary)
                        } else {
                            DisclosureGroup(vocabulary.diagnosticsRecords.title, isExpanded: $showsDiagnosticRecords) {
                                ForEach(viewModel.diagnostics.events) { event in
                                    VStack(alignment: .leading) {
                                        Text(event.code.rawValue).font(.caption)
                                        Text("\(event.category.rawValue) · \(event.phase.rawValue) · \(event.outcome.rawValue)").font(.caption2)
                                        Text(event.timestamp, style: .time).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            #if !os(watchOS) && !os(tvOS)
                            if let exported = try? viewModel.diagnostics.exportJSON() {
                                ShareLink(item: exported) { Label(vocabulary.shareDiagnosticFeedback) }
                            }
                            #endif
                            Button(vocabulary.deleteDiagnosticFeedback.title, role: .destructive) {
                                viewModel.diagnostics.deleteAll()
                            }
                        }
                    }
                }
            }
            #if os(macOS) || os(iOS) || os(visionOS)
            .formStyle(.grouped)
            #endif
        }
    }

    private func title(_ category: SBJAssistantFeedback.Category) -> String {
        switch category {
        case .helpful: vocabulary.feedbackHelpful.title
        case .wrongField: vocabulary.feedbackWrongField.title
        case .wrongValue: vocabulary.feedbackWrongValue.title
        case .wrongIntent: vocabulary.feedbackWrongIntent.title
        case .other: vocabulary.feedbackOther.title
        }
    }
}
#endif
