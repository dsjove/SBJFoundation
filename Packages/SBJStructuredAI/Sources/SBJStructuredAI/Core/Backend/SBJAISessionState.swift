import Foundation
import Observation
import SBJStructure

struct SBJAIDocumentVersion: Equatable, Sendable {
    let id: String
    let revision: Int
    let allowsEditing: Bool

    init<Root>(_ document: SBJAssistantDocument<Root>) {
        id = document.id
        revision = document.revision
        allowsEditing = document.allowsEditing
    }
}

/// Owns the prepared structural snapshot and provider session for one document version.
@MainActor
@Observable
final class SBJAISessionState {
    private(set) var structureContext: SBJSemanticReadSnapshot?
    private(set) var sessionDocument: SBJAIDocumentVersion?
    var sessionInstructions: String?
    private(set) var session: (any SBJAISession)?
    var completedTranscript: (any SBJAIHistory)?
    var sessionToolID: UUID?

    func bind<Root>(document: SBJAssistantDocument<Root>, options: SBJTraversalOptions) throws {
        structureContext = try SBJSemanticReadSnapshot(instance: document.content, traversalOptions: options)
        sessionDocument = SBJAIDocumentVersion(document)
    }

    func install(tools: any SBJAISessionTools, instructions: String) -> any SBJAISession {
        let next = tools.makeSession(instructions: instructions, history: completedTranscript)
        session = next
        return next
    }

    func invalidateSession() {
        // A cancelled provider may still be unwinding; its tool callbacks are stale.
        sessionToolID = nil
        session = nil
    }

    func clearDocument() {
        invalidateSession()
        sessionDocument = nil
        structureContext = nil
        sessionInstructions = nil
        completedTranscript = nil
    }
}
