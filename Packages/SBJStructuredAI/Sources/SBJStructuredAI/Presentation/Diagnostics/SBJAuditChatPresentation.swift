import Foundation

extension SBJAIAudit {
	/// Chat text can already occur in a provider or framework observation.
	/// Resolve the exact first recorded body, rather than styling references,
	/// headings or arbitrary diagnostic text as if they appeared in chat.
	var rowChatReferences: [UUID: [ChatContentReference]] {
		var result: [UUID: Set<ChatContentReference>] = [:]
		for event in events {
			for reference in event.chatContentReferences ?? [] {
				result[reference.eventID, default: []].insert(reference)
			}
		}
		return result.mapValues { $0.sorted { $0.location < $1.location } }
	}
}

extension SBJAIAudit.Event {
	/// Offsets are into the original payload. A chat body must not be
	/// pretty-printed as technical JSON, even if the body itself is JSON.
	func chatRanges(_ references: [SBJAIAudit.ChatContentReference]) -> [Range<String.Index>] {
		references.compactMap {
			guard $0.eventID == id, $0.location >= 0, $0.length > 0,
				  $0.location <= payload.utf16.count,
				  $0.length <= payload.utf16.count - $0.location else { return nil }
			return Range(NSRange(location: $0.location, length: $0.length), in: payload)
		}
	}
}
