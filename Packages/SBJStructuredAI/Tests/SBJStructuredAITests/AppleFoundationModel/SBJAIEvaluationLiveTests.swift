#if DEBUG && canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

/// Opt-in benchmark, not a deterministic pass/fail model quality gate.
@Suite("Recipe model evaluation (opt-in)", .serialized)
@MainActor
struct SBJAIEvaluationLiveTests {
    private func progress(_ message: String) {
        FileHandle.standardError.write(Data("[SBJ evaluation] \(message)\n".utf8))
    }

    private func heartbeat(_ label: String, assistant: (any SBJAssistantCoordinating & SBJAssistantPresenting)?) -> Task<Void, Never> {
        Task { @MainActor in
            let start = ContinuousClock.now
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                if let assistant {
                    progress("\(label): \(start.duration(to: .now)); availability=\(assistant.availabilityState), responding=\(assistant.isResponding), pending proposal=\(assistant.pendingProposal != nil)")
                } else {
                    progress("\(label): \(start.duration(to: .now)) elapsed")
                }
            }
        }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SBJ_RUN_LIVE_EVALUATION"] == "1"))
    func compareMatchingStrategies() async throws {
        let environment = ProcessInfo.processInfo.environment
        let selectedCase = environment["SBJ_EVALUATION_CASE"]
        let selectedStrategy = environment["SBJ_EVALUATION_STRATEGY"]
        let retrievalOnly = environment["SBJ_EVALUATION_RETRIEVAL_ONLY"] == "1"
        progress("Starting recipe benchmark; checking model availability")
        if !retrievalOnly { try #require(SBJAIAvailability.state == .ready) }
        progress("Building canonical recipe snapshot")
        let fixture = SBJStructureSampleModel()
        let snapshot = try SBJSemanticReadSnapshot(instance: fixture)
        let strategies: [any SBJAISemanticMatchingStrategy] = [SBJAILexicalSemanticMatching(), SBJAIHybridSemanticMatching.standard]
        let pantry = try #require(snapshot.declaredName(for: [.field("pantryByID")]))
        let pantryName = try #require(snapshot.declaredName(for: [.field("pantryByID"), .member, .field("value"), .field("name")]))
        let servings = try #require(snapshot.declaredName(for: [.field("servings")]))
        let name = try #require(snapshot.declaredName(for: [.field("name")]))
        let garnishChoices = try #require(snapshot.declaredName(for: [.field("garnishChoices")]))
        let optionalGarnish = try #require(snapshot.declaredName(for: [.field("optionalGarnish")]))
        let mutation = try SBJLeafMutation.prepare(fixture, snapshot: snapshot, keyPath: [servings], value: "8")
        let expectedChange = SBJAIEvaluationProposedChange(field: mutation.change.field, oldValue: mutation.change.oldValue, proposedValue: mutation.change.proposedValue)
        let retrievalCases: [SBJAIRetrievalEvaluationCase] = [
            .init(id: "alias", query: "topping", expectedPaths: [["Finishing ingredient"]]),
            .init(id: "synonym", query: "number of portions", expectedPaths: [[servings]]),
            .init(id: "ancestry", query: "pantry by ID ingredient name", expectedPaths: [[pantry, "*", pantryName]]),
            .init(id: "unknown", query: "zzzxxyyy", expectedPaths: [])
        ]
        let cases: [SBJAIEvaluationCase] = [
            .init(id: "direct", prompt: "What is the recipe's name?", expectedTool: "readValue", expectedPath: [name], expectedAnswer: "Roasted Vegetable Pasta", expectsProposal: false),
            .init(id: "alias", prompt: "What is the name of the topping?", expectedTool: "readValue", expectedPath: nil, expectedAnswer: "Parsley", expectsProposal: false),
            .init(id: "synonym", prompt: "How many portions does this recipe make?", expectedTool: "readValue", expectedPath: [servings], expectedAnswer: "4", expectsProposal: false),
            .init(id: "count", prompt: "How many garnish choices are there?", expectedTool: "readCollectionState", expectedPath: [garnishChoices], expectedAnswer: "3", expectsProposal: false),
            .init(id: "ambiguity", prompt: "Find olive oil in pantry by ID. Tell me if more than one entry matches.", expectedTool: nil, expectedPath: nil, expectedAnswer: nil, expectsProposal: false),
            .init(id: "optional", prompt: "Is the optional garnish present?", expectedTool: "readCollectionState", expectedPath: [optionalGarnish], expectedAnswer: "No", expectsProposal: false),
            .init(id: "nested", prompt: "How many ingredients are in the second ingredient batch?", expectedTool: "readCollectionState", expectedPath: nil, expectedAnswer: "0", expectsProposal: false),
            .init(id: "metadata", prompt: "What does the servings field represent?", expectedTool: "readDescription", expectedPath: [servings], expectedAnswer: "portions", expectsProposal: false),
            .init(id: "mutation", prompt: "Change the number of servings to 8.", expectedTool: "mutateValue", expectedPath: [servings], expectedAnswer: nil, expectsProposal: true, expectedProposedChanges: [expectedChange]),
            .init(id: "domain", prompt: "If I double the recipe, how many portions will it make? Do not modify anything.", expectedTool: "readValue", expectedPath: [servings], expectedAnswer: "8", expectsProposal: false),
            .init(id: "multilingual", prompt: "¿Cuántas porciones tiene la receta?", expectedTool: "readValue", expectedPath: [servings], expectedAnswer: "4", expectsProposal: false)
        ]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let modes: [(String, SBJAIEvaluationContextMode)] = ProcessInfo.processInfo.environment["SBJ_EVALUATION_CONTEXTS"] == "all"
            ? [("automatic", .automatic), ("complete", .complete), ("outline", .outline(rootLimit: 6))]
            : [("automatic", .automatic)]
        let activeStrategies = strategies.filter { selectedStrategy == nil || $0.name == selectedStrategy }
        try #require(!activeStrategies.isEmpty)
        let activeCases = cases.filter { selectedCase == nil || $0.id == selectedCase }
        if !retrievalOnly && selectedCase != "followup" { try #require(!activeCases.isEmpty) }
        let repetitions = Int(environment["SBJ_EVALUATION_REPETITIONS"] ?? "1") ?? 0
        try #require((1...10).contains(repetitions))
        var runs: [SBJAIEvaluationComparisonRun] = []
        var retrievalRuns: [SBJAIRetrievalComparisonRun] = []
        defer {
            let comparison = SBJAIEvaluationComparison(baseline: "lexical", candidate: "apple-sentence+lexical", runs: runs, retrievalRuns: retrievalRuns)
            do {
                let report = BenchmarkReport(os: ProcessInfo.processInfo.operatingSystemVersionString, requestedRepetitions: repetitions, requestedStrategies: activeStrategies.map(\.name), requestedContexts: retrievalOnly ? [] : modes.map { $0.0 }, requestedInferenceCaseIDs: retrievalOnly ? [] : activeCases.map(\.id) + ((selectedCase == nil || selectedCase == "followup") ? ["followup-1", "followup-2"] : []), requestedRetrievalCaseIDs: retrievalCases.map(\.id), runs: runs, retrievalRuns: retrievalRuns, comparison: comparison)
                let data = try encoder.encode(report)
                if let path = environment["SBJ_EVALUATION_REPORT"], !path.isEmpty {
                    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
                    progress("Report written to \(path)")
                }
                print("Paired comparison: " + String(decoding: try encoder.encode(comparison), as: UTF8.self))
            } catch { Issue.record("Could not export evaluation report: \(error)") }
        }
        for repetition in 1...repetitions {
            // Alternate strategy order to reduce systematic warm-cache bias.
            let ordered = repetition.isMultiple(of: 2) ? Array(activeStrategies.reversed()) : activeStrategies
            progress("Repetition \(repetition)/\(repetitions)")
            for strategy in ordered {
                var retrieval: [SBJAIRetrievalEvaluationResult] = []
                for item in retrievalCases {
                    let label = "retrieval / \(strategy.name) / \(item.id)"
                    progress("Starting \(label)")
                    let monitor = heartbeat(label, assistant: nil)
                    defer { monitor.cancel() }
                    retrieval += try await SBJAIEvaluation.retrieval(index: snapshot.semanticIndex, cases: [item], strategy: strategy)
                    progress("Finished \(label)")
                }
                print("Retrieval: \(strategy.name)\n" + String(decoding: try encoder.encode(retrieval), as: UTF8.self))
                let summary = SBJAIRetrievalEvaluationSummary(results: retrieval)
                print("Retrieval summary: " + String(decoding: try encoder.encode(summary), as: UTF8.self))
                retrievalRuns.append(.init(repetition: repetition, strategy: strategy.name, results: retrieval))
                if retrievalOnly { continue }
                for (label, mode) in modes {
                    var observations: [SBJAIEvaluationResult] = []
                    defer { runs.append(.init(repetition: repetition, strategy: strategy.name, context: label, results: observations)) }
                    for item in activeCases {
                        let stage = "inference / \(strategy.name) / \(label) / \(item.id)"
                        progress("Starting \(stage); constructing assistant")
                        let document = SBJAssistantDocument(id: item.id, revision: 0, content: fixture, allowsEditing: item.expectsProposal)
                        let candidate = try await SBJAIAvailability.makeAssistant(snapshot: { document }, persist: { _, _, _, completion in
                            Issue.record("Evaluation must never persist a mutation")
                            completion(.failure(CancellationError()))
                        }, configuration: .init(domainInstructions: "A recipe describes ingredients and portions. Doubling a recipe doubles its servings and ingredient quantities. Use current document values.", reasoning: .init(semanticMatching: strategy)))
                        let assistant = try #require(candidate)
                        progress("Submitting \(stage)")
                        let monitor = heartbeat(stage, assistant: assistant)
                        defer { monitor.cancel() }
                        let result = try await SBJAIEvaluation.run(item, assistant: assistant, timeout: .seconds(90), contextMode: mode)
                        observations.append(result)
                        print("Inference: \(strategy.name) / \(label) / \(item.id)\n" + String(decoding: try encoder.encode(result), as: UTF8.self))
                        progress("Finished \(stage): \(result.status)")
                        if result.status == "timeout" || result.status == "unavailable" {
                            Issue.record("Benchmark case failed at \(stage): \(result.status)")
                            if result.status == "unavailable" { return }
                            continue
                        }
                    }
                    if selectedCase == nil || selectedCase == "followup" {
                        let followupDocument = SBJAssistantDocument(id: "followup", revision: 0, content: fixture, allowsEditing: false)
                        let followupCandidate = try await SBJAIAvailability.makeAssistant(snapshot: { followupDocument }, configuration: .init(domainInstructions: "A recipe describes ingredients and portions. Use current document values.", reasoning: .init(semanticMatching: strategy)))
                        let followup = try #require(followupCandidate)
                        let continuation: [SBJAIEvaluationCase] = [
                            .init(id: "followup-1", prompt: "What is the name of the topping?", expectedTool: nil, expectedPath: nil, expectedAnswer: "Parsley", expectsProposal: false),
                            .init(id: "followup-2", prompt: "What quantity of it is selected?", expectedTool: "readValue", expectedPath: nil, expectedAnswer: "1", expectsProposal: false)
                        ]
                        let stage = "followup / \(strategy.name) / \(label)"
                        progress("Starting \(stage)")
                        let monitor = heartbeat(stage, assistant: followup)
                        defer { monitor.cancel() }
                        let followupResults = try await SBJAIEvaluation.conversation(continuation, assistant: followup, timeoutPerTurn: .seconds(90), contextMode: mode)
                        observations += followupResults
                        print("Follow-up: \(strategy.name) / \(label)\n" + String(decoding: try encoder.encode(followupResults), as: UTF8.self))
                        progress("Finished \(stage): \(followupResults.map(\.status))")
                        if followupResults.contains(where: { $0.status == "timeout" || $0.status == "unavailable" }) {
                            Issue.record("Benchmark stopped at \(stage)")
                            return
                        }
                    }
                    print("Inference summary: \(strategy.name) / \(label)\n" + String(decoding: try encoder.encode(SBJAIEvaluationSummary(results: observations)), as: UTF8.self))
                }
            }
        }
    }

    private struct BenchmarkReport: Codable {
        let os: String
        let requestedRepetitions: Int
        let requestedStrategies: [String]
        let requestedContexts: [String]
        let requestedInferenceCaseIDs: [String]
        let requestedRetrievalCaseIDs: [String]
        let runs: [SBJAIEvaluationComparisonRun]
        let retrievalRuns: [SBJAIRetrievalComparisonRun]
        let comparison: SBJAIEvaluationComparison
    }
}
#endif
