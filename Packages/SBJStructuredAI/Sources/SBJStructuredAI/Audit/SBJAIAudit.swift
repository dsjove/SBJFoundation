import Foundation

/// Exportable observations. Payloads represent observed communications, not inferred facts.
public struct SBJAIAudit: Codable, Sendable {
    public let events: [Event]

    /// Local inspector filtering; the exportable snapshot remains unchanged.
    public func matchingEvents(_ query: String) -> [Event] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return events }
        return events.filter {
            $0.id.uuidString.localizedStandardContains(query) ||
            $0.kind.rawValue.localizedStandardContains(query) || $0.payload.localizedStandardContains(query)
        }
    }

    /// Diagnostic implementation revision, not a persisted format version.
    static let reportingRevision = 11

    public struct Event: Codable, Sendable, Identifiable {
        public enum Kind: String, Codable, Sendable {
            case userInput, modelInput, modelOutput, actorRequest, actorResponse
            case review, execution, lifecycle, sessionConfiguration
            case providerInput, providerOutput, providerProvisionalOutput, resourceMeasurement
            case toolRequest, toolRejection, encodedEvidence, disclosurePolicy
        }
        public let id: UUID
        public let conversationID: UUID
        public let turnID: UUID?
        public let exchangeID: UUID?
        public let timestamp: Date
        public let kind: Kind
        public let payload: String
    }
}

// Turn statistics are a single exportable observation, updated as measurements
// arrive. Preserve exchange correlation inside the payload; independent explicit
// resource queries (without a turn) remain individual events.
extension SBJAIAudit.Event {
    func append(to journal: inout [Self]) {
        guard kind == .resourceMeasurement, let turnID else {
            journal.append(self)
            return
        }
        let section = exchangeID.map { "Exchange \($0):\n" + payload } ?? payload
        if let index = journal.lastIndex(where: {
            $0.kind == .resourceMeasurement && $0.conversationID == conversationID && $0.turnID == turnID
        }) {
            let previous = journal.remove(at: index)
            journal.append(.init(id: previous.id, conversationID: conversationID, turnID: turnID,
                                 exchangeID: nil, timestamp: timestamp, kind: kind,
                                 payload: previous.payload + "\n\n" + section))
        } else {
            journal.append(.init(id: id, conversationID: conversationID, turnID: turnID,
                                 exchangeID: nil, timestamp: timestamp, kind: kind,
                                 payload: "Resource statistics:\n\n" + section))
        }
    }
}
