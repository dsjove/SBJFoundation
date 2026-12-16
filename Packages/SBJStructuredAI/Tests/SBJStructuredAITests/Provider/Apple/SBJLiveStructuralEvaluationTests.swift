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
    private let servings = Scenario(question: "How many servings does the current recipe make? Use the Information Source.", expectedEvidence: #""kind": "signed", "value": 4"#, answerMarkers: ["4", "four"])
    private let calculation = Scenario(question: "How many minutes would it take to prepare three batches sequentially? Use the declared calculation, with parallel preparation false.", expectedEvidence: #""kind": "signed", "value": 60"#, answerMarkers: ["60", "sixty"])
    private func assistant(_ configuration: SBJAIConfiguration) -> SBJAssistant<SBJStructureSampleModel> {
        let sample = SBJStructureSampleModel()
        return .init(host: .init(read: { .init(id: "shared-recipe", revision: 1, content: sample, isolation: .valueSemantic, allowsEditing: false) },
                                 authorizeMethod: { _, effect in effect == .calculation }), configuration: configuration)
    }
    private func run(_ scenario: Scenario, on assistant: SBJAssistant<SBJStructureSampleModel>, label: String) async -> Result {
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
            guard event.kind == .encodedEvidence else { return false }
            return event.payload.contains(scenario.expectedEvidence) || dependencies.contains {
                $0.kind == .encodedEvidence && event.payload.contains($0.id.uuidString) && $0.payload.contains(scenario.expectedEvidence)
            }
        }
        return .init(configuration: label, question: scenario.question, answer: answer, expectedEvidence: scenario.expectedEvidence,
                     evidenceObserved: evidenceObserved,
                     answerMarkerObserved: answer.map { text in scenario.answerMarkers.contains { text.lowercased().contains($0) } } ?? false,
                     elapsedSeconds: Double(duration.seconds) + Double(duration.attoseconds) / 1e18,
                     toolCalls: events.filter { $0.kind == .toolRequest }.count, error: failure, audit: .init(events: Array(dependencies.reversed()) + events))
    }
    private func write(_ results: [Result], variable: String, fallback: String) throws {
        let path = SBJAITestEnvironment.current.value(for: variable) ?? fallback
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]; encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(results).write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    @Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_QUERY_TESTS")))
    func systemRead() async throws {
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
        let follow = await run(calculation, on: subject, label: "follow-up")
        try write([first, follow], variable: "SBJ_EVALUATION_REPORT", fallback: "/tmp/sbj-structuredai-continuity.json")
        #expect(first.evidenceObserved && first.answerMarkerObserved)
        #expect(follow.evidenceObserved && follow.answerMarkerObserved)
    }

    @Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_CONVERSATION_TESTS")))
    func nativeConversationAndParticipantSelection() async throws {
        let sample = SBJStructureSampleModel()
        let host = SBJAIHost(read: { .init(id: "shared-recipe", revision: 1, content: sample) })
        let configuration = SBJAIConfiguration(communication: .autonomous,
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
        // correctness of the entire discovery/read dialogue. Retain all evidence.
        let request = Scenario(question: "How many servings does this recipe make?", expectedEvidence: servings.expectedEvidence, answerMarkers: servings.answerMarkers)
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

    @Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_GUIDED_EVALUATION")))
    func guided() async throws {
        let subject = assistant(.init(communication: .guided))
        try #require(subject.availability == .ready)
        let result = await run(servings, on: subject, label: "system/guided/default")
        try write([result], variable: "SBJ_GUIDED_REPORT", fallback: "/tmp/sbj-structuredai-guided.json")
        #expect(result.evidenceObserved && result.answerMarkerObserved)
    }

    @Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_GUIDED_EVALUATION")))
    func guidedNaturalConversationAndUnpromptedRead() async throws {
        let sample = SBJStructureSampleModel()
        let host = SBJAIHost(read: { .init(id: "shared-recipe", revision: 1, content: sample) })
        let configuration = SBJAIConfiguration(communication: .guided, knowledgeIntegration: .init(initialDisclosure: .discovery))
        let subject = SBJAssistant(host: host, configuration: configuration)
        let fresh = SBJAssistant(host: host, configuration: configuration)
        try #require(subject.availability == .ready)
        let scenario = Scenario(question: "How many servings does this recipe make?", expectedEvidence: servings.expectedEvidence, answerMarkers: servings.answerMarkers)
        let greeting = await run(.init(question: "hello", expectedEvidence: "", answerMarkers: ["hello", "hi", "hey"]), on: subject, label: "system/guided/greeting")
        let read = await run(scenario, on: subject, label: "system/guided/unprompted-read")
        let freshRead = await run(scenario, on: fresh, label: "system/guided/fresh-unprompted-read")
        try write([greeting, read, freshRead], variable: "SBJ_GUIDED_CONVERSATION_REPORT", fallback: "/tmp/sbj-structuredai-guided-conversation.json")
        #expect(greeting.error == nil)
        #expect(greeting.answer?.isEmpty == false)
        #expect(greeting.toolCalls == 0)
        #expect(read.error == nil && read.evidenceObserved && read.answerMarkerObserved)
        #expect(freshRead.error == nil && freshRead.evidenceObserved && freshRead.answerMarkerObserved)
        // New native sessions disclose the generation schema once. Subsequent
        // calls in the same session use it for decoding without prompt duplication.
        var needsSchema = true
        var seen = Set<UUID>()
        for event in greeting.audit.events + read.audit.events + freshRead.audit.events {
            guard seen.insert(event.id).inserted else { continue }
            if event.kind == .sessionConfiguration { needsSchema = true }
            if event.kind == .providerInput {
                #expect(event.payload.contains(needsSchema ? "Native guided schema included" : "Native guided schema reused"))
                needsSchema = false
            }
        }
    }

    @Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_EVALUATION") || SBJAITestEnvironment.current.isEnabled("SBJ_RUN_COMPARATIVE_EVALUATION")))
    func comparative() async throws {
        let environment = SBJAITestEnvironment.current
        let repetitions = max(1, min(10, Int(environment.value(for: "SBJ_MATRIX_REPETITIONS") ?? "1") ?? 1))
        var results: [Result] = []
        let modes: [SBJAICommunication] = [.autonomous, .guided]
        let policies: [(SBJAIKnowledgeIntegration.InitialDisclosure, Bool)] = [(.vocabularyPreferred(), false), (.discovery, false), (.outline(depth: 1), false), (.catalog(), false), (.outline(depth: 1, nomenclature: .onDemand), false), (.outline(depth: 1, nomenclature: .complete), false), (.vocabularyPreferred(), true)]
        for mode in modes {
            for (disclosure, anchors) in policies {
                for repetition in 1...repetitions {
                    let subject = assistant(.init(communication: mode, knowledgeIntegration: .init(initialDisclosure: disclosure), encoding: .yaml(anchors: anchors)))
                    try #require(subject.availability == .ready)
                    let label = "\(mode)/\(disclosure)/anchors=\(anchors)/run=\(repetition)"
                    results.append(await run(servings, on: subject, label: label))
                    results.append(await run(calculation, on: subject, label: label))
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
