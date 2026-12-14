import Foundation
import Observation

/// Sanitized lifecycle feedback. Codes are closed, framework-defined values;
/// no error description, prompt, document identity, response or value is retained.
public struct SBJAssistantDiagnosticEvent: Codable, Identifiable, Sendable, Equatable {
    public enum Code: String, Codable, Sendable {
        case requestCancelled, requestFailed, contextLimited, communicationLimited
        case proposalRejected, proposalInvalidated, reviewFailed
        case policyDenied, validationFailed, staleReference, invalidSelection, toolFailure
        case commandIndeterminate, commandNotExecuted
    }
    public enum Category: String, Codable, Sendable {
        case cancellation, inference, resources, authorization, validation, selection, review, command, tool
    }
    public enum Phase: String, Codable, Sendable { case communication, resolution, approval, dispatch }
    public enum Outcome: String, Codable, Sendable { case failed, rejected, invalidated, cancelled, indeterminate, notExecuted }
    public let schemaVersion: Int
    public let category: Category
    public let phase: Phase
    public let outcome: Outcome
    public let id: UUID
    public let timestamp: Date
    public let turnID: UUID?
    public let code: Code

    init(code: Code, turnID: UUID?) {
        schemaVersion = 1
        id = UUID(); timestamp = Date(); self.code = code; self.turnID = turnID
        switch code {
        case .requestCancelled: category = .cancellation; phase = .communication; outcome = .cancelled
        case .requestFailed: category = .inference; phase = .communication; outcome = .failed
        case .contextLimited, .communicationLimited: category = .resources; phase = .communication; outcome = .failed
        case .proposalRejected: category = .review; phase = .approval; outcome = .rejected
        case .proposalInvalidated: category = .review; phase = .approval; outcome = .invalidated
        case .reviewFailed: category = .review; phase = .approval; outcome = .failed
        case .policyDenied: category = .authorization; phase = .resolution; outcome = .rejected
        case .validationFailed: category = .validation; phase = .resolution; outcome = .failed
        case .staleReference: category = .selection; phase = .resolution; outcome = .invalidated
        case .invalidSelection: category = .selection; phase = .resolution; outcome = .failed
        case .toolFailure: category = .tool; phase = .communication; outcome = .failed
        case .commandIndeterminate: category = .command; phase = .dispatch; outcome = .indeterminate
        case .commandNotExecuted: category = .command; phase = .dispatch; outcome = .notExecuted
        }
    }
}

/// Session-local, explicit opt-in feedback; independent of the technical audit.
@MainActor
@Observable
public final class SBJAssistantDiagnostics {
    public var isEnabled = false {
        didSet { if !isEnabled { events.removeAll() } }
    }
    public private(set) var events: [SBJAssistantDiagnosticEvent] = []

    public init() {}

    func record(_ code: SBJAssistantDiagnosticEvent.Code, turnID: UUID?) {
        guard isEnabled else { return }
        events.append(.init(code: code, turnID: turnID))
    }

    public func deleteAll() { events.removeAll() }

    public func exportJSON() throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(events), as: UTF8.self)
    }
}
