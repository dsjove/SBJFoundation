import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Turn resource statistics")
struct SBJAuditResourceBlockTests {
    @Test func combinesStagesAndExchangesWithoutCombiningTurnsOrConversations() throws {
        let conversation = UUID(), otherConversation = UUID(), turn = UUID(), otherTurn = UUID(), exchange = UUID()
        let start = Date(timeIntervalSince1970: 1), finish = Date(timeIntervalSince1970: 2)
        var journal: [SBJAIAudit.Event] = []
        let first = SBJAIAudit.Event(id: UUID(), conversationID: conversation, turnID: turn,
            exchangeID: nil, timestamp: start, kind: .resourceMeasurement, payload: "Model resources:\ncontextCapacity: 4096")
        first.append(to: &journal)
        let snapshot = SBJAIAudit(events: journal)
        let lifecycle = SBJAIAudit.Event(id: UUID(), conversationID: conversation, turnID: turn,
            exchangeID: nil, timestamp: start, kind: .lifecycle, payload: "Inference started")
        lifecycle.append(to: &journal)
        SBJAIAudit.Event(id: UUID(), conversationID: conversation, turnID: turn,
            exchangeID: exchange, timestamp: finish, kind: .resourceMeasurement, payload: "Inference resources:\nnativeInputTokens: 30").append(to: &journal)
        #expect(journal.count == 2)
        #expect(journal.first?.id == lifecycle.id)
        let block = try #require(journal.last)
        #expect(block.id == first.id && block.timestamp == finish && block.exchangeID == nil)
        #expect(block.payload.contains("contextCapacity: 4096"))
        #expect(block.payload.contains("Exchange \(exchange):\nInference resources:\nnativeInputTokens: 30"))
        #expect(snapshot.events.first?.payload.contains("nativeInputTokens") == false)
        for (conversationID, turnID) in [(conversation, Optional(otherTurn)), (otherConversation, Optional(turn)), (conversation, nil)] {
            SBJAIAudit.Event(id: UUID(), conversationID: conversationID, turnID: turnID,
                exchangeID: nil, timestamp: finish, kind: .resourceMeasurement, payload: "other: unknown").append(to: &journal)
        }
        #expect(journal.filter { $0.kind == .resourceMeasurement }.count == 4)
        #expect(journal.last?.payload == "other: unknown")
        let roundtrip = try JSONDecoder().decode(SBJAIAudit.self, from: JSONEncoder().encode(SBJAIAudit(events: journal)))
        #expect(roundtrip.events.map(\.payload) == journal.map(\.payload))
    }
}
