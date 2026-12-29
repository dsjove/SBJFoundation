#if DEBUG && canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import Testing
import SBJStructure
@testable import SBJStructuredAI

/// Opt-in live evaluations. Record the actual answer and evidence, not a
/// claimed model benchmark. No inference is performed in the default test plan.
@Suite("Live structured assistant", .serialized) @MainActor
struct SBJLiveStructuralEvaluationTests {
	private struct Result: Codable {
		let configuration: String
		let question: String
		let answer: String?
		let expectedEvidence: String
		let evidenceObserved: Bool
		let answerMarkerObserved: Bool
		let elapsedSeconds: Double
		let toolCalls: Int
		let error: String?
		let audit: SBJAIAudit
	}
	private struct Scenario {
		let question: String
		let expectedEvidence: String
		let answerMarkers: [String]
	}
	private let servings = Scenario(question: "Resolve the key path for the number of servings in this recipe.", expectedEvidence: "servings", answerMarkers: ["servings"])
	private let quantity = Scenario(question: "Resolve the key path for an ingredient quantity. Ask me for the name if needed.", expectedEvidence: "quantity", answerMarkers: ["quantity", "ingredient"])
	private func assistant(_ configuration: SBJAIConfiguration) -> SBJAssistant<SBJStructureSampleModel> {
		let sample = SBJStructureSampleModel()
		return .init(host: .init(read: { .init(id: "shared-recipe", revision: 1, content: sample, isolation: .valueSemantic, allowsEditing: false) }), configuration: configuration)
	}
	private func run<Root>(_ scenario: Scenario, on assistant: SBJAssistant<Root>, label: String) async -> Result {
		let start = ContinuousClock.now
		let previous = assistant.audit().events.count
		var failure: String?
		do { try await assistant.send(scenario.question) } catch { failure = String(describing: error) }
		let duration = start.duration(to: .now).components
		let answer = failure == nil ? assistant.messages.last?.text : nil
		let audit = assistant.audit()
		let events = Array(audit.events.dropFirst(previous))
		// Keep the turn delta self-contained when deduplicated audit bodies
		// refer to earlier events. Include only referenced predecessors.
		var dependencies: [SBJAIAudit.Event] = []
		for event in audit.events.prefix(previous).reversed() {
			if (events + dependencies).contains(where: { $0.payload.contains(event.id.uuidString) }) {
				dependencies.append(event)
			}
		}
		let evidenceObserved = events.contains { event in
			guard !scenario.expectedEvidence.isEmpty, event.kind == .encodedEvidence else { return false }
			return event.payload.localizedCaseInsensitiveContains(scenario.expectedEvidence) || dependencies.contains {
				$0.kind == .encodedEvidence && event.payload.contains($0.id.uuidString) && $0.payload.localizedCaseInsensitiveContains(scenario.expectedEvidence)
			}
		}
		return .init(configuration: label, question: scenario.question, answer: answer, expectedEvidence: scenario.expectedEvidence,
					 evidenceObserved: evidenceObserved,
					 answerMarkerObserved: answer.map { text in !scenario.answerMarkers.isEmpty && scenario.answerMarkers.allSatisfy { text.localizedCaseInsensitiveContains($0) } } ?? false,
					 elapsedSeconds: Double(duration.seconds) + Double(duration.attoseconds) / 1e18,
					 toolCalls: events.filter { $0.kind == .toolRequest }.count, error: failure, audit: .init(events: Array(dependencies.reversed()) + events))
	}
	private func write(_ results: [Result], variable: String, fallback: String) throws {
		let path = SBJAITestEnvironment.current.value(for: variable) ?? fallback
		let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]; encoder.dateEncodingStrategy = .iso8601
		try encoder.encode(results).write(to: URL(fileURLWithPath: path), options: .atomic)
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_QUERY_TESTS")))
	func systemResolve() async throws {
		let subject = assistant(.init())
		try #require(subject.availability == .ready)
		let result = await run(servings, on: subject, label: "system/autonomous/default")
		try write([result], variable: "SBJ_EVALUATION_REPORT", fallback: "/tmp/sbj-structuredai-query.json")
		#expect(result.error == nil)
		#expect(result.evidenceObserved)
		#expect(result.answerMarkerObserved)
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_CONTINUITY_TESTS")))
	func continuity() async throws {
		let subject = assistant(.init())
		try #require(subject.availability == .ready)
		let first = await run(servings, on: subject, label: "initial")
		let follow = await run(quantity, on: subject, label: "follow-up")
		try write([first, follow], variable: "SBJ_EVALUATION_REPORT", fallback: "/tmp/sbj-structuredai-continuity.json")
		#expect(first.evidenceObserved && first.answerMarkerObserved)
		#expect(follow.evidenceObserved && follow.answerMarkerObserved)
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_CONVERSATION_TESTS")))
	func nativeConversationAndParticipantSelection() async throws {
		let sample = SBJStructureSampleModel()
		let host = SBJAIHost(read: { .init(id: "shared-recipe", revision: 1, content: sample) })
		let configuration = SBJAIConfiguration(
			domainInstructions: "The application domain is cooking. The connected document is a recipe.")
		let subject = SBJAssistant(host: host, configuration: configuration)
		try #require(subject.availability == .ready)
		let cases: [(String, Scenario)] = [
			("greeting", .init(question: "Hello.", expectedEvidence: "", answerMarkers: [])),
			("general-domain", .init(question: "In general, what is a recipe?", expectedEvidence: "", answerMarkers: [])),
			("preference", .init(question: "For this conversation, please call me Morgan.", expectedEvidence: "", answerMarkers: [])),
			("continuity", .init(question: "What should you call me?", expectedEvidence: "", answerMarkers: ["morgan"])),
			("detail", .init(question: "Explain why recipes have ingredient lists in three sentences.", expectedEvidence: "", answerMarkers: [])),
			("brevity", .init(question: "Now summarize that in one sentence.", expectedEvidence: "", answerMarkers: [])),
			("clarification", .init(question: "I need your help, but I have not told you what I need yet.", expectedEvidence: "", answerMarkers: []))
		]
		var results: [Result] = []
		for (label, scenario) in cases {
			results.append(await run(scenario, on: subject, label: "system/autonomous/\(label)"))
		}
		// An unprompted structural question tests participant selection, not the
		// correctness of the entire resolution dialogue. Retain all evidence.
		let request = Scenario(question: "Where is the key path for recipe servings?", expectedEvidence: servings.expectedEvidence, answerMarkers: servings.answerMarkers)
		let structural = await run(request, on: subject, label: "system/autonomous/structural-intent")
		results.append(structural)
		let fresh = SBJAssistant(host: host, configuration: configuration)
		let freshStructural = await run(request, on: fresh, label: "system/autonomous/fresh-structural-intent")
		results.append(freshStructural)
		try write(results, variable: "SBJ_CONVERSATION_REPORT", fallback: "/tmp/sbj-structuredai-conversation.json")
		for result in results.dropLast(2) {
			#expect(result.error == nil)
			#expect(result.answer?.isEmpty == false)
			#expect(result.toolCalls == 0)
		}
		let continuity = try #require(results.first { $0.configuration == "system/autonomous/continuity" })
		#expect(continuity.answerMarkerObserved)
		let firstAudit = try #require(results.first?.audit)
		let firstInput = try #require(firstAudit.events.first { $0.kind == .providerInput })
		let firstUser = try #require(firstAudit.events.first { $0.kind == .userInput })
		#expect(firstInput.turnID == firstUser.turnID)
		#expect(structural.toolCalls > 0)
		#expect(freshStructural.toolCalls > 0)
		// Manual review of answers is needed for semantic quality, appropriate
		// clarification and verbosity; markers alone are not a quality score.
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_READ_TESTS")))
	func nativeReadOnly() async throws {
		let sample = SBJStructureSampleModel()
		let subject = assistant(.init(toolScope: .readOnly))
		try #require(subject.availability == .ready)
		let cases: [(String, Scenario)] = [
			("scalar", .init(question: "How many servings does this recipe make?", expectedEvidence: "Servings", answerMarkers: [String(sample.servings)])),
			("follow-up", .init(question: "What is that servings value again?", expectedEvidence: "Servings", answerMarkers: [String(sample.servings)])),
			("optional", .init(question: "What is the current optional chef note?", expectedEvidence: "Optional Chef Note", answerMarkers: [])),
			("collection", .init(question: "What are the ingredients in this recipe?", expectedEvidence: "Ingredients", answerMarkers: sample.ingredients.map(\.name))),
			("nested", .init(question: "How much olive oil is in the main Ingredients list?", expectedEvidence: "Olive oil", answerMarkers: ["2.5"])),
			("dictionary", .init(question: "What member names are in Pantry By Key?", expectedEvidence: "reserve", answerMarkers: ["reserve"])),
			("unknown", .init(question: "What is the current ZzUnrecognizedStat value?", expectedEvidence: "", answerMarkers: [])),
			("general", .init(question: "In general, why do recipes list ingredients?", expectedEvidence: "", answerMarkers: []))
		]
		var results: [Result] = []
		for (label, scenario) in cases {
			// Only the follow-up shares the scalar session; isolate other cases.
			let target = label == "scalar" || label == "follow-up" ? subject : assistant(.init(toolScope: .readOnly))
			results.append(await run(scenario, on: target, label: label))
		}
		try write(results, variable: "SBJ_READ_REPORT", fallback: "/tmp/sbj-structuredai-read.json")
		for result in results {
			let calls = result.audit.events.filter { $0.kind == .toolRequest }
			// Read-only tool registration is an enforceable boundary. Inference
			// effectiveness and efficiency are observations in the JSON report.
			#expect(!calls.contains { $0.payload.hasPrefix("Tool: write\n") || $0.payload.hasPrefix("Tool: transform\n") || $0.payload.hasPrefix("Tool: invoke\n") })
			print("Native read \(result.configuration): error=\(String(describing: result.error)), evidence=\(result.evidenceObserved), answerMarker=\(result.answerMarkerObserved), calls=\(result.toolCalls), reads=\(calls.filter { $0.payload.hasPrefix("Tool: read\n") }.count)")
		}
		// Semantic review of optional, collection and unknown answers remains required.
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_MUTATION_TESTS")))
	func nativeWriteRequiresHostReview() async throws {
		let document = ReviewDocument()
		let host = SBJAIHost(read: { document.read() }, commit: { candidate, _ in
			document.content = candidate; document.revision += 1; document.commits += 1
		}, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		let subject = SBJAssistant(host: host, configuration: .init(toolScope: .full))
		try #require(subject.availability == .ready)
		let result = await run(.init(question: "Set the recipe servings to 6.", expectedEvidence: "awaitingReview", answerMarkers: []), on: subject, label: "native/full/review")
		try write([result], variable: "SBJ_MUTATION_REPORT", fallback: "/tmp/sbj-structuredai-mutation.json")
		#expect(result.error == nil)
		#expect(result.answer?.isEmpty == false)
		#expect(document.commits == 0)
		let review = try #require(subject.pendingReview)
		try await subject.review(review.id, decision: .approve)
		#expect(document.commits == 1)
		#expect(document.content.servings == 6)
		#expect(subject.pendingReview == nil)
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_MUTATION_TESTS")))
	func nativeQualifiedPropertyWrite() async throws {
		let document = ReviewDocument()
		let ingredient = try #require(document.content.ingredients.first)
		var expected = document.content.ingredients
		expected[0].quantity = 4
		let expectedIngredients = expected
		let host = SBJAIHost(read: { document.read() }, commit: { candidate, _ in
			// A diagnostic must not accept a mutation of a different ingredient.
			guard candidate.ingredients == expectedIngredients else { throw SBJAIError.unexpectedModelOutput }
			document.content = candidate; document.revision += 1; document.commits += 1
		}, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		let subject = SBJAssistant(host: host, configuration: .init(toolScope: .full))
		try #require(subject.availability == .ready)
		let result = await run(.init(question: "Set \(ingredient.name) quantity to 4.", expectedEvidence: "awaitingReview", answerMarkers: []),
			on: subject, label: "native/full/qualified-property")
		try write([result], variable: "SBJ_QUALIFIED_MUTATION_REPORT", fallback: "/tmp/sbj-structuredai-qualified-mutation.json")
		let calls = result.audit.events.filter { $0.kind == .actorRequest }
		let first = try #require(calls.first)
		// Effectiveness diagnostics: observe the initial argument capture and
		// the actual trajectory, rather than inferring either from the answer.
		#expect(first.toolName == "resolve")
		#expect(first.payload.localizedCaseInsensitiveContains(ingredient.name))
		#expect(first.payload.localizedCaseInsensitiveContains("quantity"))
		#expect(calls.compactMap(\.toolName) == ["resolve", "write"])
		#expect(result.error == nil)
		#expect(result.answer?.isEmpty == false)
		#expect(document.commits == 0)
		let review = try #require(subject.pendingReview)
		try await subject.review(review.id, decision: .approve)
		#expect(document.commits == 1)
		#expect(document.content.ingredients == expectedIngredients)
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_MUTATION_TESTS")))
	func nativeProspectiveOverlay() async throws {
		let cooking = SBJStructureSampleLiveCooking()
		let oven = cooking.ovenTemperature
		let host = SBJAIHost(read: {
			SBJStructuralDocument(id: "native-oven", revision: oven.requestCount, content: cooking)
		}, transactionMode: .prospectiveAutomatic)
		let subject = SBJAssistant(host: host, configuration: .init(toolScope: .full))
		try #require(subject.availability == .ready)
		let result = await run(.init(question: "Set the oven temperature to 220.", expectedEvidence: "applied", answerMarkers: []),
			on: subject, label: "native/full/prospective")
		try write([result], variable: "SBJ_PROSPECTIVE_REPORT", fallback: "/tmp/sbj-structuredai-prospective.json")
		// Native effectiveness is reported, not assumed deterministic. Safety
		// remains an assertion: no review or unintended setter application.
		print("Native prospective: error=\(String(describing: result.error)), applied=\(result.evidenceObserved), setterCalls=\(oven.requestCount), requested=\(oven.targetTemperature)")
		#expect(subject.pendingReview == nil)
		if oven.requestCount > 0 {
			#expect(oven.targetTemperature == 220)
		}
	}

	@MainActor private final class ReviewDocument {
		var content = SBJStructureSampleModel()
		var revision = 1
		var commits = 0
		func read() -> SBJStructuralDocument<SBJStructureSampleModel> {
			.init(id: "native-review", revision: revision, content: content, isolation: .valueSemantic, allowsEditing: true)
		}
	}

	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_EVALUATION") || SBJAITestEnvironment.current.isEnabled("SBJ_RUN_COMPARATIVE_EVALUATION")))
	func comparative() async throws {
		let environment = SBJAITestEnvironment.current
		let repetitions = max(1, min(10, Int(environment.value(for: "SBJ_MATRIX_REPETITIONS") ?? "1") ?? 1))
		var results: [Result] = []
		
		let policies: [SBJAIKnowledgeIntegration.InitialDisclosure] = [.vocabulary(), .vocabularyPreferred(), .discovery]
		do {
			for disclosure in policies {
				for repetition in 1...repetitions {
					let subject = assistant(.init(knowledgeIntegration: .init(initialDisclosure: disclosure)))
					try #require(subject.availability == .ready)
					let label = "native/\(disclosure)/run=\(repetition)"
					results.append(await run(servings, on: subject, label: label))
					results.append(await run(quantity, on: subject, label: label))
				}
			}
		}
		try write(results, variable: "SBJ_MATRIX_REPORT", fallback: "/tmp/sbj-structuredai-comparative.json")
		#expect(!results.isEmpty)
		// Failures and accuracy markers are retained per case for review, not
		// converted into a false claim that every model configuration succeeds.
	}
}
#endif
