import Foundation
import Testing
import SBJStructuredSemantics
import SBJLocalization
@testable import SBJStructuredAI

@Suite("Turn resource statistics")
struct SBJAuditResourceBlockTests {
	@Test func progressUsesChatVocabularyAndRoundTripsWithoutChangingTheRawAudit() throws {
		let phase: SBJAssistantProgress = .reading
		let event = SBJAIAudit.Event(id: UUID(), conversationID: UUID(), turnID: UUID(), exchangeID: nil,
			timestamp: Date(timeIntervalSince1970: 1), kind: .progress, payload: phase.rawValue, progress: phase)
		let oldEvent = SBJAIAudit.Event(id: UUID(), conversationID: event.conversationID, turnID: nil,
			exchangeID: nil, timestamp: event.timestamp, kind: .lifecycle, payload: "Legacy observation")
		let audit = SBJAIAudit(events: [event, oldEvent])
		let vocabulary = SBJAssistantVocabulary(overrides: [
			"reading": .init(title: "Retrieving sample"),
			"audit.progress": .init(title: "Conversation stage")
		])
		#expect(vocabulary.auditPayload(event) == vocabulary.progress(phase).title)
		#expect(vocabulary.auditEvents(audit, matching: "Retrieving sample").map(\.id) == [event.id])
		#expect(vocabulary.auditEvents(audit, matching: "Conversation stage").map(\.id) == [event.id])
		#expect(vocabulary.auditPayload(oldEvent) == oldEvent.payload)
		#expect(audit.events.first?.payload == phase.rawValue)
		let data = try JSONEncoder().encode(audit)
		let decoded = try JSONDecoder().decode(SBJAIAudit.self, from: data)
		#expect(decoded.events.first?.progress == phase)
		#expect(decoded.events.last?.progress == nil)
		#expect(decoded.events.last?.kind == .lifecycle)
		#expect(SBJAIAudit.Event.Kind.allCases.allSatisfy { !vocabulary.auditTitle($0).title.isEmpty })
	}

	@Test func toolTitlesUseTypedIdentityAndPreserveLegacyDecoding() throws {
		let conversation = UUID()
		let request = SBJAIAudit.Event(id: UUID(), conversationID: conversation, turnID: UUID(), exchangeID: UUID(),
			timestamp: Date(), kind: .actorRequest, payload: "Opaque request", toolName: "write")
		let old = SBJAIAudit.Event(id: UUID(), conversationID: conversation, turnID: nil, exchangeID: nil,
			timestamp: Date(), kind: .actorRequest, payload: "resolve")
		let audit = SBJAIAudit(events: [request, old])
		let vocabulary = SBJAssistantVocabulary()
		#expect(vocabulary.auditTitle(request) == vocabulary.auditTitle(.actorRequest).title + " — write")
		#expect(vocabulary.auditTitle(old) == vocabulary.auditTitle(.actorRequest).title)
		#expect(vocabulary.auditEvents(audit, matching: "write").map(\.id) == [request.id])
		let encoded = try JSONEncoder().encode(audit)
		let decoded = try JSONDecoder().decode(SBJAIAudit.self, from: encoded)
		#expect(decoded.events.first?.toolName == "write")
		#expect(decoded.events.last?.toolName == nil)
		#expect(decoded.events.first?.payload == request.payload)
		#expect(decoded.events.last?.chatContentReferences == nil)
	}

	@Test func chatStylingReferencesActualBodiesNotTechnicalHeadingsOrRepeatedReferences() throws {
		var index = SBJAuditContentIndex()
		let conversation = UUID(), turn = UUID(), originalID = UUID(), answerID = UUID(), unrelatedID = UUID()
		let body = "Set to 100% ✓ 🚂"
		let contents: [SBJAuditContent] = [.init(name: "Response", text: body)]
		let payload = index.render("Provider observation", contents: contents, eventID: originalID)
		let response = SBJAIAudit.Event(id: originalID, conversationID: conversation, turnID: turn, exchangeID: nil,
			timestamp: Date(), kind: .providerOutput, payload: payload)
		let completed = index.render("Completed assistant message", contents: contents, eventID: answerID)
		let references = index.chatReferences(for: contents)
		let answer = SBJAIAudit.Event(id: answerID, conversationID: conversation, turnID: turn, exchangeID: nil,
			timestamp: Date(), kind: .assistantOutput, payload: completed, chatContentReferences: references)
		let unrelated = SBJAIAudit.Event(id: unrelatedID, conversationID: conversation, turnID: turn, exchangeID: nil,
			timestamp: Date(), kind: .providerOutput, payload: "Not displayed")
		let audit = SBJAIAudit(events: [response, unrelated, answer])
		let decoded = try JSONDecoder().decode(SBJAIAudit.self, from: JSONEncoder().encode(audit))
		let spans = response.chatRanges(decoded.rowChatReferences[response.id] ?? [])
		#expect(spans.map { String(payload[$0]) } == [body])
		#expect(completed.contains("See audit event " + originalID.uuidString))
		#expect(!completed.contains(body))
		#expect(decoded.rowChatReferences[answer.id] == nil)
		#expect(decoded.rowChatReferences[unrelated.id] == nil)
		#expect(decoded.matchingEvents("Provider observation").map(\.id) == [response.id])
	}

	@Test func helpNomenclatureCoversAuditCategoriesAndDirectionSymbols() {
		let vocabulary = SBJAssistantVocabulary()
		#expect(SBJAIAudit.Event.Kind.allCases.allSatisfy { vocabulary.auditTitle($0).details?.isEmpty == false })
		for endpoint in SBJAIAudit.Event.Kind.Endpoint.allCases {
			let entry = vocabulary[dynamicMember: "audit.endpoint." + endpoint.rawValue]
			#expect(entry.symbol == SBJAssistantAuditSymbology.all[endpoint.rawValue])
			#expect(entry.details?.isEmpty == false)
		}
		#expect(vocabulary[dynamicMember: "audit.direction"].symbol == SBJAssistantAuditSymbology.direction)
		#expect(vocabulary[dynamicMember: "audit.outlineBullet"].symbol == SBJAssistantAuditSymbology.outlineBullet)
	}

	@Test func timingsAreCorrelatedAcrossInterleavedCallsAndUnaffectedByFiltering() throws {
		let conversation = UUID(), turn = UUID(), provider = UUID(), firstTool = UUID(), secondTool = UUID()
		func event(_ kind: SBJAIAudit.Event.Kind, _ seconds: TimeInterval, _ exchange: UUID? = nil,
				   turnID: UUID? = nil, noTurn: Bool = false) -> SBJAIAudit.Event {
			.init(id: UUID(), conversationID: conversation, turnID: noTurn ? nil : (turnID ?? turn), exchangeID: exchange,
				  timestamp: Date(timeIntervalSince1970: seconds), kind: kind, payload: kind.rawValue)
		}
		let user = event(.userInput, 10)
		let modelInput = event(.modelInput, 11, provider)
		let providerInput = event(.providerInput, 12, provider)
		let first = event(.toolRequest, 13, firstTool)
		let firstActor = event(.actorRequest, 14, firstTool)
		let second = event(.toolRequest, 15, secondTool)
		let secondActor = event(.actorRequest, 16, secondTool)
		let secondResponse = event(.actorResponse, 17, secondTool)
		let firstResponse = event(.actorResponse, 18, firstTool)
		let evidence = event(.encodedEvidence, 19, firstTool)
		let providerOutput = event(.providerOutput, 20, provider)
		let modelOutput = event(.modelOutput, 21, provider)
		let answer = event(.assistantOutput, 22)
		let unrelated = event(.userInput, 100, turnID: UUID())
		let idle = event(.hostLifecycle, 200, noTurn: true)
		let initialization = UUID()
		let warming = event(.modelPreparation, 201, initialization, noTurn: true)
		let created = event(.sessionLifecycle, 203, initialization, noTurn: true)
		let audit = SBJAIAudit(events: [user, modelInput, providerInput, first, firstActor, second,
									   secondActor, secondResponse, firstResponse, evidence,
									   providerOutput, modelOutput, answer, unrelated, idle, warming, created])
		let timings = audit.rowTimings
		#expect(timings[user.id] == nil)
		#expect(timings[modelInput.id] == .init(seconds: 1, basis: .eventGap))
		#expect(timings[secondResponse.id] == .init(seconds: 1, basis: .actor))
		#expect(timings[firstResponse.id] == .init(seconds: 4, basis: .actor))
		#expect(timings[evidence.id] == .init(seconds: 6, basis: .tool))
		#expect(timings[providerOutput.id] == .init(seconds: 8, basis: .provider))
		#expect(timings[modelOutput.id] == .init(seconds: 10, basis: .framework))
		#expect(timings[answer.id] == .init(seconds: 12, basis: .turn))
		#expect(timings[unrelated.id] == nil)
		#expect(timings[idle.id] == nil)
		#expect(timings[warming.id] == nil)
		#expect(timings[created.id] == .init(seconds: 2, basis: .eventGap))
		#expect(audit.matchingEvents("actorResponse").map(\.id) == [secondResponse.id, firstResponse.id])
		#expect(audit.rowTimings[firstResponse.id] == timings[firstResponse.id])
	}

	@Test func outlineRetainsChronologyAndCorrelatedLevelsAcrossInterleavedCalls() {
		let conversation = UUID(), turn = UUID(), provider = UUID(), firstTool = UUID(), secondTool = UUID()
		func event(
			_ kind: SBJAIAudit.Event.Kind,
			_ exchange: UUID? = nil,
			turnID: UUID? = nil,
			idle: Bool = false
		) -> SBJAIAudit.Event {
			.init(id: UUID(), conversationID: conversation, turnID: idle ? nil : (turnID ?? turn),
				exchangeID: exchange, timestamp: Date(), kind: kind, payload: kind.rawValue)
		}
		let prompt = event(.userInput)
		let model = event(.modelInput, provider)
		let submitted = event(.providerInput, provider)
		let native = event(.providerToolCall, provider)
		let first = event(.toolRequest, firstTool)
		let firstActor = event(.actorRequest, firstTool)
		let second = event(.toolRequest, secondTool)
		let secondActor = event(.actorRequest, secondTool)
		let firstResult = event(.actorResponse, firstTool)
		let secondResult = event(.actorResponse, secondTool)
		let evidence = event(.encodedEvidence, firstTool)
		let execution = event(.execution, secondTool)
		let nativeOutput = event(.providerToolOutput, provider)
		let answer = event(.assistantOutput)
		let unrelated = event(.actorResponse, firstTool, turnID: UUID())
		let idle = event(.hostLifecycle, idle: true)
		let audit = SBJAIAudit(events: [prompt, model, submitted, native, first, firstActor, second,
			secondActor, firstResult, secondResult, evidence, execution, nativeOutput, answer, unrelated, idle])
		let levels = audit.rowOutlineLevels
		#expect(audit.events.map { levels[$0.id] } == [0, 1, 2, 3, 3, 4, 3, 4, 4, 4, 4, 4, 3, 1, 1, 0])
		#expect(audit.matchingEvents("actorResponse").map(\.id) == [firstResult.id, secondResult.id, unrelated.id])
		#expect(audit.matchingEvents("actorResponse").map { levels[$0.id] } == [4, 4, 1])
	}

	@Test func formattedAuditJSONPreservesRawObservationsAndLiteralValues() throws {
		let json = #"{"path":["Hello","Motor"],"value":12345678901234567890,"label":"[x] \"quoted\"","empty":[]}"#
		let raw = "resolve\n" + json + "\nsearchComplete: true"
		let event = SBJAIAudit.Event(id: UUID(), conversationID: UUID(), turnID: UUID(), exchangeID: UUID(),
			timestamp: Date(), kind: .actorResponse, payload: raw)
		let formatted = SBJAssistantVocabulary().auditPayload(event)
		#expect(formatted.hasPrefix("resolve\n{\n"))
		#expect(formatted.contains("\n  \"path\": [\n    \"Hello\""))
		#expect(formatted.contains("12345678901234567890"))
		#expect(formatted.contains(#""label": "[x] \"quoted\"""#))
		#expect(formatted.contains(#""empty": []"#))
		#expect(formatted.hasSuffix("}\nsearchComplete: true"))
		#expect(event.payload == raw)
		let decoded = try JSONDecoder().decode(SBJAIAudit.self, from: JSONEncoder().encode(SBJAIAudit(events: [event])))
		#expect(decoded.events.first?.payload == raw)
		let user = SBJAIAudit.Event(id: UUID(), conversationID: event.conversationID, turnID: event.turnID, exchangeID: nil,
			timestamp: event.timestamp, kind: .userInput, payload: json)
		#expect(SBJAssistantVocabulary().auditPayload(user) == json)
	}

	@Test func descriptionsPreserveLiteralPathsAndDistinguishUnavailableFromNull() {
		let path = SBJResolvedKeyPath(components: [.key("Hello"), .ordinal(2), .key("Motor")])
		let request = SBJPathRequest.write(path: path, value: .number(100))
		#expect(request.auditDescription.contains("[\"Hello\", 2, \"Motor\"]"))
		#expect(request.auditDescription.contains("100"))
		#expect(!request.auditDescription.contains("SBJStructuredSemantics."))
		let response = SBJPathResponse.write(.init(path: path, outcome: .committed(value: .null)))
		let absent = SBJPathResponse.write(.init(path: path, outcome: .committed(value: nil)))
		#expect(response.description.contains(response.encodingNode.flow))
		#expect(response.description != absent.description)
		#expect(!response.description.contains("SBJStructuredAI."))
		#expect(SBJAIResourceLimits().description.contains("maximumToolCalls: 16"))
		#expect(!SBJAIResourceLimits().description.contains("SBJAIResourceLimits"))
	}

	@Test func directionIsTypedAndLocalObservationsAreNotCommunication() {
		typealias Kind = SBJAIAudit.Event.Kind
		#expect(Kind.userInput.route.0 == .user && Kind.userInput.route.1 == .assistant)
		#expect(Kind.assistantOutput.route.0 == .assistant && Kind.assistantOutput.route.1 == .user)
		#expect(Kind.actorRequest.route.0 == .framework && Kind.actorRequest.route.1 == .actor)
		#expect(Kind.actorResponse.route.0 == .actor && Kind.actorResponse.route.1 == .framework)
		#expect(Kind.resourceMeasurement.route.1 == nil)
		#expect(Kind.failure.route.1 == nil)
		#expect(SBJAssistantVocabulary().auditTitle(.actorRequest).title == "Internal actor request")
	}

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
