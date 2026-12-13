import Foundation
import SwiftUI
import SBJLocalization

/// Reusable, opt-in feedback presentation owned by the assistant view.
/// No domain model or host persistence API is required.
///
/// Feedback events remain session-local and sanitized. Export is possible only
/// through the explicit ShareLink action; no diagnostics are sent automatically.
@MainActor
public struct SBJAssistantFeedbackView: View {

	private let vocabulary: SBJAssistantVocabulary
	@Bindable private var feedback: SBJAssistantFeedback
	@Environment(\.dismiss) private var dismiss
	private let turnID: UUID
	private let revision: Int
	private let title: String?

	public init(
		feedback: SBJAssistantFeedback,
		turnID: UUID,
		revision: Int,
		title: String? = nil,
		vocabulary: SBJAssistantVocabulary = .init()
	) {
		self.vocabulary = vocabulary
		self.feedback = feedback
		self.turnID = turnID
		self.revision = revision
		self.title = title
	}

	public var body: some View {
		NavigationStack {
			Form {
				Toggle(vocabulary.collectDiagnostics.title, isOn: $feedback.isEnabled)
                    .accessibility(vocabulary.collectDiagnostics)
				Text(vocabulary.privacyDescription.title)
					.font(.caption)

				if feedback.isEnabled {
					ForEach(feedback.events) { event in
						VStack(alignment: .leading) {
							Text(event.diagnostic.category.rawValue).font(.headline)
							Text("\(event.diagnostic.phase.rawValue) · \(event.diagnostic.outcome.rawValue) · \(event.diagnostic.code)")
								.font(.caption)
							Text(event.timestamp, style: .time).font(.caption2)
						}
					}
#if !os(tvOS)
					ShareLink(item: feedback.exportJSON) {
						Label(vocabulary.exportDiagnostics)
					}
                    .accessibility(vocabulary.exportDiagnostics)
#endif
					Button(vocabulary.deleteDiagnostics.title, role: .destructive) {
						feedback.deleteAll()
					}
                    .accessibility(vocabulary.deleteDiagnostics)
				}

				Section(vocabulary.reportMistake.title) {
					Button(vocabulary.wrongField.title) { record(.wrongField) }
                        .accessibility(vocabulary.wrongField)
					Button(vocabulary.wrongIntent.title) { record(.wrongIntent) }
                        .accessibility(vocabulary.wrongIntent)
					Button(vocabulary.wrongValue.title) { record(.wrongValue) }
                        .accessibility(vocabulary.wrongValue)
				}
				.disabled(!feedback.isEnabled)
			}
			.navigationTitle(title ?? vocabulary.feedbackTitle.title)
			.toolbar {
				ToolbarItem { Button(vocabulary.done.title) { dismiss() }.accessibility(vocabulary.done) }
			}
		}
		.frame(minWidth: 360, minHeight: 360)
	}

	private func record(_ category: SBJAssistantDiagnostic.Category) {
		feedback.recordCorrection(turnID: turnID, revision: revision, category: category)
	}
}
