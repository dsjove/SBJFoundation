import Foundation
import SwiftUI
import SBJLocalization

/// A command review and equipment receipt are not document change summaries.
@MainActor
struct SBJAICommandStatusView: View {
    let vocabulary: SBJAssistantVocabulary
    let execution: SBJAICommandExecution
    let reviewOwner: UUID
    let canDispatch: Bool
    let displayError: (String) -> String
    @State private var error: String?

    var body: some View {
        if execution.state != .idle {
            VStack(alignment: .leading, spacing: 8) {
                switch execution.state {
                case .idle:
                    EmptyView()
                case .awaitingApproval(let request):
                    Label(vocabulary.commandReview).font(.headline)
                    details(request)
                    Text(vocabulary.commandNoDispatch.title).font(.caption)
                    HStack {
                        Spacer()
                        Button(vocabulary.reject.title, role: .cancel) {
                            perform { try execution.reject(id: request.id) }
                        }
                        .buttonStyle(.bordered)
                        .disabled(request.id != reviewOwner)
                        Button(vocabulary.commandDispatch.title) {
                            perform { try execution.approve(id: request.id) }
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibility(vocabulary.commandDispatch)
                        .disabled(!canDispatch || request.id != reviewOwner)
                    }
                case .awaitingAcknowledgment(let request):
                    Text(vocabulary.commandAwaiting.title).font(.headline)
                    details(request)
                    Button(vocabulary.commandStopWaiting.title) { execution.stopWaiting(id: request.id) }
                case .uncertain(let request, let reason):
                    Text(vocabulary.commandUncertain.title).font(.headline)
                    details(request)
                    Text(reason)
                    Text(vocabulary.commandUnknownGuidance.title).font(.caption)
                case .completed(let request, let acknowledgment):
                    switch acknowledgment {
                    case .executed(let result):
                        Text(vocabulary.commandExecuted.title).font(.headline)
                        details(request)
                        Text(result)
                    case .notExecuted(let result):
                        Text(vocabulary.commandNotExecuted.title).font(.headline)
                        details(request)
                        Text(result)
                    case .indeterminate(let reason):
                        Text(vocabulary.commandUncertain.title).font(.headline)
                        details(request)
                        Text(reason)
                    }
                case .rejected(let request):
                    Text(vocabulary.commandRejected.title).font(.headline)
                    details(request)
                }
                if let error { Text(error).foregroundStyle(.secondary) }
            }
            .onChange(of: execution.pendingReview?.id) { _, id in
                if id != nil { error = nil }
            }
            .padding()
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func details(_ request: SBJAICommandRequest) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(request.destination.name).font(.subheadline.weight(.semibold))
            Text("\(vocabulary.commandTarget.title): \(request.destination.target)")
            if !request.selection.parameterNames.isEmpty {
                Text(request.selection.parameterNames.joined(separator: ", ")).font(.caption)
            }
            ScrollView {
                Text("\(vocabulary.commandArguments.title): \(String(decoding: request.selection.arguments, as: UTF8.self))")
                    .font(.caption.monospaced())
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 120)
        }
    }

    private func perform(_ action: () throws -> Void) {
        error = nil
        do { try action() }
        catch { self.error = displayError(error.localizedDescription) }
    }
}
