import Foundation
import Observation

/// Guided conversation is scoped to document identity, not snapshot revision.
@MainActor
@Observable
final class SBJAIGuidedHistory {
    var conversation = SBJAIGuidedConversation()
    private(set) var documentID: String?

    func reset() {
        conversation = .init()
        documentID = nil
    }

    func bind(to documentID: String?) {
        guard self.documentID != documentID else { return }
        reset()
        self.documentID = documentID
    }

    func finishProposal(id: UUID, status: SBJAIGuidedConversation.Turn.Status, documentID: String?, revision: Int?) {
        conversation.finishProposal(id: id, status: status, revision: documentID == self.documentID ? revision : nil)
    }
}
