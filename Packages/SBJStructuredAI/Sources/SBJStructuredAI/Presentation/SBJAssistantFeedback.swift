import Foundation

/// Explicit user assessment; contains no response, prompt or document contents.
public struct SBJAssistantFeedback: Codable, Identifiable, Sendable {
    public enum Category: String, Codable, CaseIterable, Sendable {
        case helpful, wrongField, wrongValue, wrongIntent, other
    }
    public let id: UUID
    public let messageID: UUID
    public let timestamp: Date
    public let category: Category

    init(messageID: UUID, category: Category) {
        id = UUID(); timestamp = Date(); self.messageID = messageID; self.category = category
    }
}
