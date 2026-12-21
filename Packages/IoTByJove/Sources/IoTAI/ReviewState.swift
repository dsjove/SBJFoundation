import Foundation

/// Tracks exact review evidence independently of model availability.
@MainActor
struct ReviewState {
	private(set) var snapshot: IoTAISnapshot?
	private(set) var revision = 0
	private var consumedSelections = Set<UUID>()
	private var consumedRequests = Set<UUID>()

	mutating func update(_ current: IoTAISnapshot?) {
		if snapshot != current {
			snapshot = current
			revision += 1
		}
	}

	func resolve(
		documentID: String,
		revision: Int,
		selectionID: UUID,
		command: IoTAICommand,
		arguments: Data
	) throws -> (IoTAISnapshot, ResolvedFacilityAction) {
		guard !consumedSelections.contains(selectionID),
			let snapshot,
			snapshot.report.sessionID.uuidString == documentID,
			self.revision == revision else { throw IoTAIError.stale }
		return (snapshot, try snapshot.resolve(command, arguments: arguments))
	}

	/// Consume both identities before invoking host code; a failed dispatch is not retried.
	mutating func consume(selectionID: UUID, requestID: UUID) -> Bool {
		guard !consumedSelections.contains(selectionID), !consumedRequests.contains(requestID) else { return false }
		consumedSelections.insert(selectionID)
		consumedRequests.insert(requestID)
		return true
	}
}
