import Foundation
import Observation

/// A bounded, chronological record of host events, independent of any assistant.
@MainActor
@Observable
public final class FacilityEventLog {
	public struct Entry: Identifiable, Equatable, Sendable {
		public let id: UUID
		public let timestamp: Date
		public let message: String
	}

	public private(set) var entries: [Entry] = []
	private let capacity: Int

	public init(capacity: Int = 200) {
		precondition(capacity > 0)
		self.capacity = capacity
	}

	public func append(_ message: String, at timestamp: Date = .now) {
		entries.append(.init(id: UUID(), timestamp: timestamp, message: message))
		if entries.count > capacity { entries.removeFirst(entries.count - capacity) }
	}
}
