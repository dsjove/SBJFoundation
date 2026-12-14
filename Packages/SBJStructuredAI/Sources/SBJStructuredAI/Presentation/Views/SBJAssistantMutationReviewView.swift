#if canImport(SwiftUI)
import SwiftUI
import SBJStructure

/// Candidate-bound review controls reusable in a consumer-owned presentation.
@MainActor
public struct SBJAssistantMutationReviewView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        if let review = viewModel.pendingReview {
            VStack(alignment: .leading) {
                switch review.content {
                case .document(let changes):
                Text(viewModel.vocabulary.reviewDocument.title).font(.headline)
                ScrollView {
                    ForEach(Array(changes.enumerated()), id: \.offset) { entry in
                        VStack(alignment: .leading) {
                            Text(verbatim: entry.element.address).font(.caption.bold())
                            Text(verbatim: viewModel.vocabulary.reviewBefore.title + ": " + (entry.element.before ?? "—"))
                            Text(verbatim: viewModel.vocabulary.reviewAfter.title + ": " + (entry.element.after ?? "—"))
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.frame(maxHeight: 220).textSelection(.enabled)
                case .command(let request):
                    Text(viewModel.vocabulary.reviewCommand.title).font(.headline)
                    Text(verbatim: request.selection.method.definition.sourceName)
                    Text(verbatim: viewModel.vocabulary.reviewDestination.title + ": " + request.destination.title + " (" + request.destination.id + ")")
                    Text(verbatim: viewModel.vocabulary.reviewDocumentID.title + ": " + request.selection.documentID + " · " + viewModel.vocabulary.reviewRevision.title + " " + String(request.selection.revision))
                    Text(verbatim: viewModel.vocabulary.reviewReceiver.title + ": " + request.selection.instancePath.joined(separator: "/"))
                    Text(verbatim: viewModel.vocabulary.reviewArguments.title + ": " + String(decoding: request.selection.arguments, as: UTF8.self)).textSelection(.enabled)
                    Text(viewModel.vocabulary.reviewCommandWarning.title).font(.caption)
                }
                HStack {
                    Button(viewModel.vocabulary.reviewReject.title) { Task { await viewModel.review(review.id, decision: .reject) } }
                    Spacer()
                    Button(viewModel.vocabulary.reviewApprove.title) { Task { await viewModel.review(review.id, decision: .approve) } }
                }
            }.padding()
        }
    }
}
#endif
