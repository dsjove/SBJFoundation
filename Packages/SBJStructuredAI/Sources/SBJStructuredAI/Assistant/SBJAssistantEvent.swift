import Foundation

public enum SBJAssistantActivity: Sendable, Equatable {
    case idle
    case preparing
    case communicating
    case awaitingReview(UUID)
}

/// Observable execution stage of an active turn, not model reasoning or a completion estimate.
public enum SBJAssistantProgress: Sendable, Equatable {
    case preparingModel
    case preparingContext
    case preparingSession
    case thinking
    case resolving
    case describing
    case reading
    case preparingChange
    case returningEvidence
    case waitingForModel
    case responding
    case finishingResponse
}

public enum SBJAIReviewDecision: Sendable {
    case approve
    case reject
}

public struct SBJAIReview: Sendable, Identifiable {
    public let id: UUID
    public let content: Content

    public enum Content: Sendable {
        case document([Change])
        case command(SBJAICommandRequest)
    }

    public struct Change: Sendable {
        public let address: String
        public let before: String?
        public let after: String?
    }
}

public struct SBJAssistantMessage: Sendable, Identifiable {
    public enum Role: Sendable, Equatable { case user, assistant, error, status }
    public let id: UUID
    public let role: Role
    public let text: String
}

public enum SBJAssistantEvent: Sendable {
    case availabilityChanged(SBJAIAvailability)
    case activityChanged(SBJAssistantActivity)
    case progressChanged(SBJAssistantProgress?)
    case message(SBJAssistantMessage)
    case provisionalTextChanged(String?)
    case reviewRequested(SBJAIReview)
    case reviewResolved(UUID, SBJAIReviewOutcome)
    case commandAcknowledged(UUID, SBJAICommandAcknowledgment)
}

public enum SBJAIReviewOutcome: Sendable {
    case rejected
    case invalidated
    case committed
    case dispatched
    case acknowledged(SBJAICommandAcknowledgment)
    case failed(String)
}
