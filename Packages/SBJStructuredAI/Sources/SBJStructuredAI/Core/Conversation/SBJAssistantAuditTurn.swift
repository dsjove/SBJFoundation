import Foundation
import Observation

/// Session-local, host-visible communication record. Never supplied to inference.
public struct SBJAssistantAuditTurn: Identifiable, Sendable, Equatable, Codable {
    public let id: UUID
    public let expression: String
    public let startedAt: Date
    public let documentRevision: Int
    public let provider: String
    public let strategy: String
    public let build: String
    /// Last observed request/review disposition; inspect events for the complete history.
    public internal(set) var status: String
    public internal(set) var events: [String]
    public internal(set) var diagnostics: [String]
    public internal(set) var providerTranscript: String?

    public var exportText: String {
        var lines = ["Turn: \(id)", "Started: \(startedAt.ISO8601Format())", "Document revision: \(documentRevision)",
                     "Provider: \(provider)", "Strategy: \(strategy)", build, "Human expression: \(expression)",
                     "Status: \(status)", "", "Lifecycle and communication:"]
        lines += events
        lines += ["", "Request diagnostics:"]
        lines += diagnostics
        if let providerTranscript {
            lines += ["", "Provider-reported transcript (may include preceding turns):", providerTranscript]
        }
        return lines.joined(separator: "\n")
    }
}

/// Deliberately independent of prepared document versions and model history.
@MainActor
@Observable
final class SBJAssistantAuditJournal {
    private(set) var documentID: String?
    private(set) var turns: [SBJAssistantAuditTurn] = []

    func bind(_ id: String?) {
        guard id != documentID else { return }
        reset()
        documentID = id
    }

    func reset() {
        turns.removeAll()
        documentID = nil
    }

    func begin(id: UUID, expression: String, revision: Int, provider: String, strategy: String, build: String) {
        turns.append(.init(id: id, expression: expression, startedAt: .now, documentRevision: revision,
                           provider: provider, strategy: strategy, build: build, status: "responding",
                           events: [], diagnostics: [], providerTranscript: nil))
    }

    func event(_ id: UUID, _ text: String, status: String? = nil) {
        guard let index = turns.lastIndex(where: { $0.id == id }) else { return }
        turns[index].events.append("\(Date.now.ISO8601Format()): \(text)")
        if let status { turns[index].status = status }
    }

    func capture(_ id: UUID, diagnostics: [String], transcript: String?, status: String) {
        guard let index = turns.lastIndex(where: { $0.id == id }) else { return }
        turns[index].diagnostics = diagnostics
        turns[index].providerTranscript = transcript
        turns[index].status = status
    }
}
