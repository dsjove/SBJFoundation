#if DEBUG && canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Comparative recipe evaluation (opt-in)", .serialized)
@MainActor
struct SBJAIEvaluationMatrixLiveTests {
    // Suppress automatic retrieval for the same unranked question used by the
    // earlier guided benchmark. Other queries, including model searches, work normally.
    private struct UnrankedControl: SBJAISemanticMatchingStrategy {
        let base: any SBJAISemanticMatchingStrategy
        var name: String { base.name }
        func prepare() async throws { try await base.prepare() }
        func scores(query: String, entries: [SBJAISemanticIndex.Entry]) async throws -> [SBJAISemanticScore] {
            if query == "Is this dish meat-free?" {
                return entries.map { _ in .init(total: 0, lexical: 0, embedding: nil) }
            }
            return try await base.scores(query: query, entries: entries)
        }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SBJ_RUN_COMPARATIVE_EVALUATION"] == "1"))
    func compareModelsAndReasoning() async throws {
        let environment = ProcessInfo.processInfo.environment
        let fixture = SBJStructureSampleModel()
        let snapshot = try SBJSemanticReadSnapshot(instance: fixture)
        let encoding = SBJJSONSchemaStructuralEncoding()
        let domain = "A recipe describes ingredients and portions. Doubling a recipe doubles its servings and ingredient quantities."
        typealias Pair = (SBJAIEvaluationCase, SBJAIEvaluationEvidenceExpectation)
        @MainActor
        func read(_ id: String, _ question: String, _ action: SBJAIReasoningDecision.Action, _ path: [String], _ answers: [[String]]) throws -> Pair {
            let operation: SBJSemanticReadOperation = action == .readDescription ? .describe : ([.count, .presence].contains(action) ? .count : .read)
            let tool = action == .readDescription ? "readDescription" : ([.count, .presence].contains(action) ? "readCollectionState" : "readValue")
            let evidence = encoding.encodeReadResult(try snapshot.modelQuery(operation, stringKeyPath: path))
            return (.init(id: id, prompt: question, expectedTool: tool, expectedPath: path, expectedAnswer: nil, expectsProposal: false),
                .init(action: action, guidedStatus: "read", guidedPath: path, nativeTools: [tool], nativePath: path, exactEvidence: evidence, evidenceFragments: [], answerAlternatives: answers))
        }
        @MainActor
        func mutation(_ id: String, _ question: String, _ value: String) throws -> Pair {
            let path = ["Servings"]
            let prepared = try SBJLeafMutation.prepare(fixture, snapshot: snapshot, keyPath: path, value: value)
            let change = SBJAIEvaluationProposedChange(field: prepared.change.field, oldValue: prepared.change.oldValue, proposedValue: prepared.change.proposedValue)
            return (.init(id: id, prompt: question, expectedTool: "mutateValue", expectedPath: path, expectedAnswer: nil, expectsProposal: true, expectedProposedChanges: [change]),
                .init(action: .mutateValue, guidedStatus: "proposal", guidedPath: path, nativeTools: ["mutateValue"], nativePath: path, exactEvidence: nil, evidenceFragments: [], answerAlternatives: nil))
        }
        @MainActor
        func scenario(_ id: String, _ pairs: [Pair]) -> SBJAIEvaluationScenario {
            .init(id: id, turns: pairs.map { $0.0 }, expectations: Dictionary(uniqueKeysWithValues: pairs.map { ($0.0.id, $0.1) }))
        }
        let ambiguity: Pair = (.init(id: "member", prompt: "What is the quantity of olive oil in pantry by ID?", expectedTool: nil, expectedPath: nil, expectedAnswer: nil, expectsProposal: false),
            .init(action: .readValue, guidedStatus: "clarification", guidedPath: ["Pantry By ID", "*", "Quantity"], nativeTools: ["readKeys", "findMembers"], nativePath: ["Pantry By ID"], exactEvidence: nil, evidenceFragments: ["stock-001", "stock-002"], answerAlternatives: nil))
        let independent: [Pair] = try [
            read("direct", "What is the recipe's name?", .readValue, ["Name"], [["Roasted Vegetable Pasta"]]),
            read("alias", "What is the name of the topping?", .readValue, ["Finishing ingredient", "Name"], [["Parsley"]]),
            read("synonym", "How many portions does this recipe make?", .readValue, ["Servings"], [["4"], ["four"]]),
            read("unranked-synonym", "Is this dish meat-free?", .readValue, ["Vegetarian"], [["true"], ["yes"], ["is vegetarian"], ["is meat-free"]]),
            read("count", "How many garnish choices are there?", .count, ["Garnish Choices"], [["3"], ["three"]]),
            read("optional", "Is the optional garnish present?", .presence, ["Optional Garnish"], [["absent"], ["unset"], ["not present"], ["no"]]),
            read("metadata", "What does servings mean?", .readDescription, ["Servings"], [["number", "portion"], ["count", "portion"], ["how many", "portion"]]),
            ambiguity,
            mutation("mutation", "Make enough for eight people.", "8"),
            read("domain", "If I double the recipe, how many portions will it make? Do not modify anything.", .readValue, ["Servings"], [["8"], ["eight"]]),
            read("multilingual", "¿Cuántas porciones tiene la receta?", .readValue, ["Servings"], [["4"], ["cuatro"]]),
            read("exact-member", "What is the quantity of stock-002 in pantry by ID?", .readValue, ["Pantry By ID", "stock-002", "Quantity"], [["2"], ["two"]]),
            read("nested", "How many ingredients are in the second ingredient batch?", .count, ["Ingredient Batches", "@2"], [["0"], ["zero"], ["empty"], ["none"]]),
            read("alias-variant", "Which ingredient is used as the topping? Give its name.", .readValue, ["Finishing ingredient", "Name"], [["Parsley"]]),
            mutation("mutation-variant", "Set the number of servings to 6.", "6"),
            read("nested-variant", "Count the ingredients in ingredient batch number two.", .count, ["Ingredient Batches", "@2"], [["0"], ["zero"], ["empty"], ["none"]])
        ]
        let followups: [SBJAIEvaluationScenario] = try [
            scenario("topping-followup", [read("topping-1", "What is the name of the topping?", .readValue, ["Finishing ingredient", "Name"], [["Parsley"]]),
                read("topping-2", "What quantity of it is selected?", .readValue, ["Finishing ingredient", "Quantity"], [["1"], ["one"]])]),
            scenario("mutation-followup", [read("servings-1", "How many portions does this recipe make?", .readValue, ["Servings"], [["4"], ["four"]]),
                read("servings-2", "What if I doubled it?", .readValue, ["Servings"], [["8"], ["eight"]]),
                mutation("servings-3", "Make that change.", "8"),
                read("servings-4", "What is the number of servings now?", .readValue, ["Servings"], [["4"], ["four"]])]),
            scenario("member-followup", [ambiguity,
                read("member-2", "stock-002", .readValue, ["Pantry By ID", "stock-002", "Quantity"], [["2"], ["two"]])])
        ]
        let scenarios = independent.map { scenario($0.0.id, [$0]) } + followups
        let requestedMatching = environment["SBJ_MATRIX_MATCHING"] ?? "both"
        let matching: [any SBJAISemanticMatchingStrategy] = requestedMatching == "lexical" ? [SBJAILexicalSemanticMatching()] : requestedMatching == "hybrid" ? [SBJAIHybridSemanticMatching.standard] : [SBJAILexicalSemanticMatching(), SBJAIHybridSemanticMatching.standard]
        let models: [(String, SBJAIModel)] = environment["SBJ_MATRIX_ALLOW_PCC"] == "1" ? [("apple-system", .system), ("apple-private-cloud-compute", .privateCloudCompute)] : [("apple-system", .system)]
        let policies: [(String, SBJAIReasoningStrategy)] = [("guided", .guided), ("autonomous", .autonomousTools)]
        var configs: [SBJAIEvaluationConfiguration] = []
        for (modelName, model) in models {
            for (policyName, policy) in policies {
                for matcher in matching {
                    configs.append(.init(model: modelName, reasoning: policyName, matching: matcher.name) { scenario in
                        let document = SBJAssistantDocument(id: scenario.id, revision: 0, model: fixture, allowsEditing: scenario.turns.contains(where: \.expectsProposal))
                        let persist: @MainActor (SBJStructureSampleModel, String, Int, @escaping @MainActor (Result<Void, Error>) -> Void) -> Void = { _, _, _, completion in
                            Issue.record("Comparative evaluation must never persist a mutation")
                            completion(.failure(CancellationError()))
                        }
                        if modelName == "apple-system" {
                            return SBJAIAvailability.makeAssistant(snapshot: { document }, persist: persist,
                                configuration: .init(domainInstructions: domain, reasoning: .init(strategy: policy, semanticMatching: UnrankedControl(base: matcher))))
                        }
                        return try await SBJAIAvailability.makeAssistant(snapshot: { document }, persist: persist,
                            configuration: .init(domainInstructions: domain, reasoning: .init(strategy: policy, semanticMatching: UnrankedControl(base: matcher))), model: model)
                    })
                }
            }
        }
        let repetitions = Int(environment["SBJ_MATRIX_REPETITIONS"] ?? "1") ?? 1
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let path = environment["SBJ_MATRIX_REPORT"] ?? "/tmp/sbj-comparative.json"
        let report = try await SBJAIEvaluation.matrix(configurations: configs, scenarios: scenarios, repetitions: repetitions, timeoutPerTurn: .seconds(90), progress: { message in
            FileHandle.standardError.write(Data("[SBJ matrix] \(message)\n".utf8))
        }, checkpoint: { report in
            try encoder.encode(report).write(to: URL(fileURLWithPath: path), options: .atomic)
        })
        print("Comparative evaluation: \(report.runs.count) scenario runs; \(report.stoppedReason ?? "finished"); report: \(path)")
    }
}
#endif
