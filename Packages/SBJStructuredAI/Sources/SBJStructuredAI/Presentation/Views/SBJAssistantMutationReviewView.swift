#if canImport(SwiftUI)
import SwiftUI
import SBJStructure
import SBJStructuredSemantics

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
						VStack(alignment: .leading, spacing: 10) {
							ForEach(Array(changes.enumerated()), id: \.offset) { entry in
								if entry.offset > 0 { Divider() }
								VStack(alignment: .leading, spacing: 4) {
									Text(verbatim: entry.element.address).font(.caption.bold())
									Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 3) {
										reviewValue(viewModel.vocabulary.reviewBefore.title, value: entry.element.before)
										reviewValue(viewModel.vocabulary.reviewAfter.title, value: entry.element.after)
									}
								}
								.frame(maxWidth: .infinity, alignment: .leading)
							}
						}
						.frame(maxWidth: .infinity, alignment: .leading)
					}
					.frame(maxHeight: 220)
					#if !os(watchOS) && !os(tvOS)
					.textSelection(.enabled)
					#endif
				case .command(let request):
					Text(viewModel.vocabulary.reviewCommand.title).font(.headline)
					Text(verbatim: request.selection.method.definition.sourceName)
					Text(verbatim: viewModel.vocabulary.reviewDestination.title + ": " + request.destination.title + " (" + request.destination.id + ")")
					Text(verbatim: viewModel.vocabulary.reviewDocumentID.title + ": " + request.selection.documentID + " · " + viewModel.vocabulary.reviewRevision.title + " " + String(request.selection.revision))
					Text(verbatim: viewModel.vocabulary.reviewReceiver.title + ": " + request.selection.instancePath.joined(separator: "/"))
					Text(verbatim: viewModel.vocabulary.reviewArguments.title + ": " + String(decoding: request.selection.arguments, as: UTF8.self))
					#if !os(watchOS) && !os(tvOS)
					.textSelection(.enabled)
					#endif
					Text(viewModel.vocabulary.reviewCommandWarning.title).font(.caption)
				}
				HStack {
					Button(viewModel.vocabulary.reviewReject.title) { Task { await viewModel.review(review.id, decision: .reject) } }
						.buttonStyle(.bordered)
					Spacer()
					Button(viewModel.vocabulary.reviewApprove.title) { Task { await viewModel.review(review.id, decision: .approve) } }
						.buttonStyle(.borderedProminent)
				}
			}
			.padding(12)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
			.overlay {
				RoundedRectangle(cornerRadius: 12)
					.strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 1)
					.allowsHitTesting(false)
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 8)
		}
	}

	private func reviewValue(_ title: String, value: SBJSchemaValue?) -> some View {
		GridRow(alignment: .firstTextBaseline) {
			Text(verbatim: title + ":")
				.foregroundStyle(.secondary)
			Text(verbatim: value?.reviewText ?? "—")
				.frame(maxWidth: .infinity, alignment: .leading)
				.fixedSize(horizontal: false, vertical: true)
		}
	}
}
#endif
