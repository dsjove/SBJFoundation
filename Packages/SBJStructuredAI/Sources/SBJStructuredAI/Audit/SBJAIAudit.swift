import Foundation

/// Exportable observations. Payloads represent observed communications, not inferred facts.
public struct SBJAIAudit: Codable, Sendable {
    public let events: [Event]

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
