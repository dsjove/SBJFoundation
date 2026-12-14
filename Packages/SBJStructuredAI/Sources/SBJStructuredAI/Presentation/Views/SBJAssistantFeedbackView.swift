#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization

@MainActor
public struct SBJAssistantFeedbackView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    @Environment(\.dismiss) private var dismiss
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            Text(viewModel.vocabulary.feedback.title).font(.headline)
            Text(viewModel.vocabulary.feedbackPrivacy.title).font(.caption)
            Toggle(viewModel.vocabulary.collectDiagnostics.title, isOn: Binding(
                get: { viewModel.diagnostics.isEnabled }, set: { viewModel.diagnostics.isEnabled = $0 }))
            Text(viewModel.vocabulary.diagnosticsPrivacy.title).font(.caption)
            if viewModel.diagnostics.isEnabled {
                ForEach(viewModel.diagnostics.events) { event in
                    VStack(alignment: .leading) {
                        Text(event.code.rawValue).font(.caption)
                        Text("\(event.category.rawValue) · \(event.phase.rawValue) · \(event.outcome.rawValue)").font(.caption2)
                        Text(event.timestamp, style: .time).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                #if !os(watchOS) && !os(tvOS)
                if let exported = try? viewModel.diagnostics.exportJSON() {
                    ShareLink(item: exported) { Label(viewModel.vocabulary.shareDiagnosticFeedback) }
                        .disabled(viewModel.diagnostics.events.isEmpty)
                }
                #endif
                Button(viewModel.vocabulary.deleteDiagnosticFeedback.title, role: .destructive) {
                    viewModel.diagnostics.deleteAll()
                }.disabled(viewModel.diagnostics.events.isEmpty)
            }
            ForEach(SBJAssistantFeedback.Category.allCases, id: \.self) { category in
                Button(title(category)) { viewModel.recordFeedback(category); dismiss() }
                    .disabled(!viewModel.messages.contains { $0.role == .assistant })
            }
            #if !os(watchOS) && !os(tvOS)
            ShareLink(item: viewModel.exportFeedback()) { Label(viewModel.vocabulary.shareFeedback) }
                .disabled(viewModel.feedback.isEmpty)
            #endif
            Button(viewModel.vocabulary.feedbackDelete.title, role: .destructive, action: viewModel.deleteFeedback)
                .disabled(viewModel.feedback.isEmpty)
            Button(viewModel.vocabulary.done.title) { dismiss() }
        }.padding()
        }
    }
    private func title(_ category: SBJAssistantFeedback.Category) -> String {
        switch category {
        case .helpful: viewModel.vocabulary.feedbackHelpful.title
        case .wrongField: viewModel.vocabulary.feedbackWrongField.title
        case .wrongValue: viewModel.vocabulary.feedbackWrongValue.title
        case .wrongIntent: viewModel.vocabulary.feedbackWrongIntent.title
        case .other: viewModel.vocabulary.feedbackOther.title
        }
    }
}
#endif
