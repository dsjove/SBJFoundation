import Foundation

/// Exportable observations. Payloads represent observed communications, not inferred facts.
public struct SBJAIAudit: Codable, Sendable {
	public let events: [Event]

	/// Local inspector filtering; the exportable snapshot remains unchanged.
	public func matchingEvents(_ query: String) -> [Event] {
		matchingEvents(query) { _, _ in false }
	}

	/// Let the inspector also search localized titles and progress text.
	func matchingEvents(_ query: String, additionalMatch: (Event, String) -> Bool) -> [Event] {
		let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !query.isEmpty else { return events }
		return events.filter {
			$0.id.uuidString.localizedStandardContains(query) ||
			$0.kind.rawValue.localizedStandardContains(query) || $0.toolName?.localizedStandardContains(query) == true || $0.payload.localizedStandardContains(query) || additionalMatch($0, query)
		}
	}

	/// Diagnostic implementation revision, not a persisted format version.
	static let reportingRevision = 22

	/// Exact first occurrence of a body that was displayed in chat.
	/// UTF-16 offsets refer to the original, unformatted event payload.
	public struct ChatContentReference: Codable, Sendable, Hashable {
		public let eventID: UUID
		public let location: Int
		public let length: Int
	}

	public struct Event: Codable, Sendable, Identifiable {
		public enum Kind: String, Codable, Sendable, CaseIterable {
			case userInput, assistantOutput, modelInput, modelOutput, actorRequest, actorResponse
			case review, execution, lifecycle, sessionConfiguration
			case providerInput, providerOutput, providerProvisionalOutput, resourceMeasurement
			case toolRequest, toolRejection, encodedEvidence, disclosurePolicy
			case requestedConfiguration, registrationCandidate, nativeRegistrationCandidate
			case progress, modelPreparation, sessionLifecycle, history, turnLifecycle
			case providerLifecycle, providerMeasurement, providerInference
			case providerToolCall, providerToolMetadata, providerToolOutput, providerReasoning
			case evidenceDelivery, resourceLimit, failure, hostLifecycle
		}
		public let id: UUID
		public let conversationID: UUID
		public let turnID: UUID?
		public let exchangeID: UUID?
		public let timestamp: Date
		public let kind: Kind
		public let payload: String
		/// Only progress observations carry the typed phase. Older audits omit it.
		public let progress: SBJAssistantProgress?
		/// Tool identity observed at the source; absent for unrelated and older events.
		public let toolName: String?
		/// Chat body references retain deduplication without copying or guessing text.
		public let chatContentReferences: [ChatContentReference]?

		init(
			id: UUID,
			conversationID: UUID,
			turnID: UUID?,
			exchangeID: UUID?,
			timestamp: Date,
			kind: Kind,
			payload: String,
			progress: SBJAssistantProgress? = nil,
			toolName: String? = nil,
			chatContentReferences: [ChatContentReference]? = nil
		) {
			self.id = id
			self.conversationID = conversationID
			self.turnID = turnID
			self.exchangeID = exchangeID
			self.timestamp = timestamp
			self.kind = kind
			self.payload = payload
			self.progress = progress
			self.toolName = toolName
			self.chatContentReferences = chatContentReferences
		}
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

// A presentation projection over the original chronological observations.
// A correlated interval and an ordinary event gap are deliberately distinct.
// Never use the filtered list or an unrelated turn as a timing baseline.
extension SBJAIAudit {
	struct RowTiming: Equatable {
		enum Basis: String, Equatable {
			case eventGap, actor, tool, provider, framework, turn
		}
		let seconds: TimeInterval
		let basis: Basis
	}

	struct TimingKey: Hashable {
		let conversationID: UUID
		let turnID: UUID?
		let exchangeID: UUID?
		let kind: Event.Kind
	}

	var rowTimings: [UUID: RowTiming] {
		var result: [UUID: RowTiming] = [:]
		var observed: [TimingKey: Date] = [:]
		var previous: [TimingKey: Date] = [:]
		for event in events {
			guard event.turnID != nil || event.exchangeID != nil else { continue }
			// Explicitly correlated initialization events are outside a user
			// turn. Never group unrelated idle events by conversation alone.
			let initialization = event.turnID == nil ? event.exchangeID : nil
			func key(_ kind: Event.Kind, exchange: UUID?) -> TimingKey {
				.init(conversationID: event.conversationID, turnID: event.turnID, exchangeID: exchange ?? initialization, kind: kind)
			}
			let turnKey = key(.userInput, exchange: nil)
			func paired(_ kind: Event.Kind, basis: RowTiming.Basis, exchange: UUID?) -> RowTiming? {
				guard let start = observed[key(kind, exchange: exchange)] else { return nil }
				let seconds = event.timestamp.timeIntervalSince(start)
				return seconds >= 0 ? .init(seconds: seconds, basis: basis) : nil
			}
			let timing: RowTiming?
			switch event.kind {
			case .actorResponse:
				timing = event.exchangeID.flatMap { paired(.actorRequest, basis: .actor, exchange: $0) }
			case .encodedEvidence:
				timing = event.exchangeID.flatMap { paired(.toolRequest, basis: .tool, exchange: $0) }
			case .providerOutput:
				timing = event.exchangeID.flatMap { paired(.providerInput, basis: .provider, exchange: $0) }
			case .modelOutput:
				timing = event.exchangeID.flatMap { paired(.modelInput, basis: .framework, exchange: $0) }
			case .assistantOutput:
				timing = paired(.userInput, basis: .turn, exchange: nil)
			default: timing = nil
			}
			if let timing {
				result[event.id] = timing
			} else if event.kind != .userInput, let start = previous[turnKey] {
				let seconds = event.timestamp.timeIntervalSince(start)
				if seconds >= 0 { result[event.id] = .init(seconds: seconds, basis: .eventGap) }
			}
			// Keep the first submission for a correlated request rather than
			// resetting the start on multiple observations of the same exchange.
			let observationKey = key(event.kind, exchange: event.exchangeID)
			if observed[observationKey] == nil { observed[observationKey] = event.timestamp }
			previous[turnKey] = event.timestamp
		}
		return result
	}
}

// Chronological outline of observed cause/effect boundaries, not object
// graph scope. Keep native and bridge calls at the same outline level: their
// different identities do not establish a one-to-one causal link.
extension SBJAIAudit {
	private struct OutlineExchange: Hashable {
		let conversationID: UUID
		let turnID: UUID
		let exchangeID: UUID

		init?(_ event: Event) {
			guard let turnID = event.turnID, let exchangeID = event.exchangeID else { return nil }
			self.conversationID = event.conversationID
			self.turnID = turnID
			self.exchangeID = exchangeID
		}
	}

	/// Compute from the entire journal so filtering cannot change indentation.
	var rowOutlineLevels: [UUID: Int] {
		let requests = Set(events.filter { $0.kind == .toolRequest }.compactMap(OutlineExchange.init))
		let rejected = Set(events.filter { $0.kind == .toolRejection }.compactMap(OutlineExchange.init))
		let provider = Set(events.filter { $0.kind == .providerInput || $0.kind == .modelInput }.compactMap(OutlineExchange.init))
		var result: [UUID: Int] = [:]
		for event in events {
			let level: Int
			if event.turnID == nil {
				level = event.exchangeID != nil && event.kind != .requestedConfiguration ? 1 : 0
			} else {
				let exchange = OutlineExchange(event)
				let hasRequest = exchange.map { requests.contains($0) } ?? false
				let hasTool = hasRequest || (exchange.map { rejected.contains($0) } ?? false)
				let hasProvider = exchange.map { provider.contains($0) } ?? false
				switch event.kind {
				case .userInput: level = 0
				case .providerInput, .providerOutput, .providerProvisionalOutput,
					 .providerLifecycle, .providerMeasurement, .providerInference, .providerReasoning:
					level = exchange == nil ? 1 : 2
				case .providerToolCall, .providerToolOutput, .toolRequest:
					level = exchange == nil ? 1 : 3
				case .providerToolMetadata:
					level = exchange == nil ? 1 : 4
				case .toolRejection:
					level = hasRequest ? 4 : (exchange == nil ? 1 : 3)
				case .actorRequest, .actorResponse, .encodedEvidence, .evidenceDelivery,
					 .execution, .failure, .resourceLimit:
					level = hasTool ? 4 : (hasProvider ? 2 : 1)
				default: level = 1
				}
			}
			result[event.id] = level
		}
		return result
	}
}

extension SBJAIAudit.Event.Kind {
	enum Endpoint: String, CaseIterable {
		case user, assistant, framework, model, actor, host
	}

	/// Only real communication boundaries get a directional arrow.
	/// Local lifecycle, measurements and failures are not messages.
	var route: (Endpoint, Endpoint?) {
		switch self {
		case .userInput: (.user, .assistant)
		case .assistantOutput: (.assistant, .user)
		case .modelInput, .providerInput: (.framework, .model)
		case .modelOutput, .providerOutput, .providerProvisionalOutput: (.model, .framework)
		case .actorRequest: (.framework, .actor)
		case .actorResponse: (.actor, .framework)
		case .toolRequest, .providerToolCall: (.model, .framework)
		case .encodedEvidence, .providerToolOutput: (.framework, .model)
		case .progress: (.assistant, .user)
		case .providerToolMetadata, .providerReasoning, .providerInference,
			 .providerLifecycle, .providerMeasurement, .nativeRegistrationCandidate: (.model, nil)
		case .review, .hostLifecycle: (.host, nil)
		case .toolRejection, .evidenceDelivery, .execution, .lifecycle, .sessionConfiguration,
			 .resourceMeasurement, .disclosurePolicy, .requestedConfiguration,
			 .registrationCandidate, .modelPreparation, .sessionLifecycle,
			 .history, .turnLifecycle, .resourceLimit, .failure: (.framework, nil)
		}
	}
}
