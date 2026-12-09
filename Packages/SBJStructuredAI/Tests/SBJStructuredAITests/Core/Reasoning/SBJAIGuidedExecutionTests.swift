#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@MainActor
struct SBJAIGuidedExecutionTests {
    private enum ScriptError: Error { case exhausted }
    private final class Script: SBJAIInterpretationStrategy {
        var decisions: [SBJAIReasoningDecision]
        var requests: [SBJAIInterpretationRequest] = []
        init(_ decisions: [SBJAIReasoningDecision]) { self.decisions = decisions }
        func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
            requests.append(request)
            guard !decisions.isEmpty else { throw ScriptError.exhausted }
            return decisions.removeFirst()
        }
    }
    private func workflow(_ snapshot: SBJSemanticReadSnapshot, _ script: Script,
                          current: @escaping @MainActor () -> Bool,
                          stage: (@MainActor ([String], String) throws -> SBJStructuralChangeSummary)?) -> SBJAIGuidedExecution {
        .init(snapshot: snapshot, strategy: script, matching: SBJAILexicalSemanticMatching(),
              encoding: SBJJSONSchemaStructuralEncoding(), isCurrent: current, stageMutation: stage, maxAttempts: 3)
    }
    // Isolate execution from retrieval: provide the declaration the scripted model selects.
    private func candidate(_ path: [String], in snapshot: SBJSemanticReadSnapshot) throws -> SBJAISemanticIndex.Candidate {
        let entry = try #require(snapshot.semanticIndex.entries.first { $0.path == path })
        return .init(path: entry.path, memberPositions: entry.memberPositions, kind: entry.kind,
                     optionalDepth: entry.declaration?.optionalDepth, writable: nil, score: 1, lexical: 1, embedding: nil)
    }
    @Test func readsActualValueAndRepairsInvalidOperation() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([
            .init(action: .count, path: ["Name"], selectors: [], value: "", detail: ""),
            .init(action: .readValue, path: ["Name"], selectors: [], value: "Made up", detail: "")
        ])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Recipe name?", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .read)
        #expect(outcome.evidence.contains("Roasted Vegetable Pasta"))
        #expect(outcome.evidencePresentation == "Name: \(outcome.evidence)")
        #expect(!outcome.evidence.contains("Made up"))
        #expect(outcome.attempts.count == 2)
        #expect(script.requests.last?.feedback.contains("incompatibleOperation") == true)
    }
    @Test func ambiguousMemberNeverSelectsAnArbitraryKey() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([.init(action: .readValue, path: ["Pantry By ID", "*", "Quantity"],
            selectors: [.init(position: 2, expression: "olive oil")], value: "", detail: "")])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Olive oil quantity?", domain: "Recipe", allowsMutation: false, candidates: [try candidate(["Pantry By ID", "*", "Quantity"], in: snapshot)])
        #expect(outcome.status == .clarification)
        #expect(outcome.evidence.contains("stock-001"))
        #expect(outcome.evidence.contains("stock-002"))
        #expect(script.requests.first?.runtimeMemberReference(parent: ["Pantry By ID"], previousMembers: []) == "Olive oil")
    }
    @Test func inspectionPrioritizesChildrenAndRepeatedRequestsStop() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let inspect = SBJAIReasoningDecision(action: .inspectStructure, path: ["Finishing ingredient"], selectors: [], value: "", detail: "")
        let script = Script([inspect, inspect, inspect])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Topping?", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .unresolved)
        #expect(script.requests.count == 2)
        #expect(script.requests[1].declarations.prefix(5).contains { $0.path == ["Finishing ingredient", "Name"] })
    }
    @Test func mutationStagesExistingTransactionWithoutPersistence() async throws {
        let document = SBJAssistantDocument(id: "recipe", revision: 1, model: SBJStructureSampleModel(), allowsEditing: true)
        let snapshot = try SBJSemanticReadSnapshot(instance: document.model)
        let transaction = SBJAssistantTransaction(snapshot: { document }, persist: { _, _, _, completion in
            Issue.record("Unexpected persistence")
            completion(.failure(CancellationError()))
        })
        let script = Script([.init(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "")])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: { path, value in
            let proposal = try SBJLeafMutation.prepare(document.model, snapshot: snapshot, keyPath: path, value: value)
            return try transaction.stage(document: document, location: proposal.location, replacement: proposal.replacement, changes: [proposal.change])
        }).run(expression: "Set servings to eight", domain: "Recipe", allowsMutation: true, candidates: [])
        #expect(outcome.status == .proposal)
        #expect(transaction.canApprove)
        #expect(transaction.summary?.changes.first?.proposedValue == "8")
        #expect(document.model.servings != 8)
        transaction.discardPending()
    }
    @Test func exactDictionaryKeysAndNestedOrdinalsResolve() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([.init(action: .readValue, path: ["Pantry By ID", "*", "Quantity"],
            selectors: [.init(position: 2, expression: "stock-002")], value: "", detail: "")])
        let exact = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Quantity of stock-002?", domain: "Recipe", allowsMutation: false, candidates: [try candidate(["Pantry By ID", "*", "Quantity"], in: snapshot)])
        #expect(exact.status == .read)
        #expect(exact.path == ["Pantry By ID", "stock-002", "Quantity"])
        #expect(exact.evidence == "value: 2")
        #expect(exact.evidencePresentation == "Pantry By ID / stock-002 / Quantity: value: 2")
        let nestedScript = Script([.init(action: .count, path: ["Ingredient Batches", "*"],
            selectors: [.init(position: 2, expression: "@2")], value: "", detail: "")])
        let nested = try await workflow(snapshot, nestedScript, current: { true }, stage: nil)
            .run(expression: "Count ingredients in the second batch.", domain: "Recipe", allowsMutation: false, candidates: [try candidate(["Ingredient Batches", "*"], in: snapshot)])
        #expect(nested.status == .read)
        #expect(nested.path == ["Ingredient Batches", "@2"])
        #expect(nested.evidence.contains("count: 0"))
    }

    @Test func searchIsBoundedAndIndependentStructureRemainsVisible() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([
            .init(action: .searchStructure, path: [], selectors: [], value: "", detail: "portions"),
            .init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "")
        ])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "How many portions?", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .read)
        #expect(outcome.path == ["Servings"])
        #expect(script.requests.count == 2)
        #expect(script.requests[1].declarations.contains { $0.path == ["Vegetarian"] })
    }

    @Test func runtimeNamesPrioritizeMemberDeclarationsAndPreserveAmbiguity() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let index = SBJAIRuntimeMemberIndex(snapshot: snapshot)
        let pantry = ["Pantry By ID"]
        let path = pantry + ["*", "Quantity"]
        let names = index.matches("What is the quantity of Olive oil?")
        #expect(Set(names.filter { $0.collectionPath == pantry }.map(\.key)) == ["stock-001", "stock-002"])
        #expect(index.matches("stock-002x").filter { $0.collectionPath == pantry }.isEmpty)
        let selected = SBJAIReasoningDecision(action: .readValue, path: path,
            selectors: [.init(position: 2, expression: "stock-002")], value: "", detail: "Read quantity")
        let script = Script([selected])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "What is stock-002's quantity?", domain: "Recipe", allowsMutation: false,
                 candidates: [try candidate(["Servings"], in: snapshot)])
        let request = try #require(script.requests.first)
        #expect(request.declarations.first?.path == path)
        #expect(request.runtimeMemberReference(parent: pantry, previousMembers: []) == "stock-002")
        #expect(request.declarations.contains { $0.path == ["Servings"] })
        #expect(try request.prompt(declarations: request.declarations).contains("Matched runtime members"))
        #expect(result.evidence == "value: 2")

        var history = SBJAIGuidedConversation()
        history.append(id: UUID(), revision: 1, expression: "What is stock-002's quantity?", decision: selected,
                       path: result.path, evidence: result.evidence, answer: "2", status: .read)
        let followup = Script([.init(action: .readValue, path: path,
            selectors: [.init(position: 2, expression: "stock-001")], value: "", detail: "")])
        let second = try await workflow(snapshot, followup, current: { true }, stage: nil)
            .run(expression: "What about stock-001?", domain: "Recipe", allowsMutation: false, candidates: [], conversation: history)
        #expect(followup.requests.first?.declarations.first?.path == path)
        #expect(followup.requests.first?.runtimeMemberReference(parent: pantry, previousMembers: []) == "stock-001")
        #expect(second.evidence == "value: 1")
    }

    @Test func runtimeIndexTraversesNestedCollectionsAndRespectsCurrentSnapshot() throws {
        var model = SBJStructureSampleModel()
        let initial = SBJAIRuntimeMemberIndex(snapshot: try .init(instance: model))
        let nested = initial.matches("Carrot").filter { $0.collectionPath == ["Ingredient Batches", "*"] }
        #expect(nested.count == 1)
        #expect(nested.first?.resolvedCollectionPath == ["Ingredient Batches", "@1"])
        model.pantryByID.removeValue(forKey: "stock-002")
        let revised = SBJAIRuntimeMemberIndex(snapshot: try .init(instance: model))
        #expect(initial.matches("stock-002").contains { $0.collectionPath == ["Pantry By ID"] })
        #expect(!revised.matches("stock-002").contains { $0.collectionPath == ["Pantry By ID"] })
    }

    @Test func failedMemberResolutionDoesNotPromoteFailedPath() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let failed = ["Pantry By ID", "*", "Quantity"]
        let correct = ["Servings"]
        let script = Script([
            .init(action: .readValue, path: failed, selectors: [.init(position: 2, expression: "nonexistent")], value: "", detail: ""),
            .init(action: .readValue, path: correct, selectors: [], value: "", detail: "")
        ])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "How many portions?", domain: "Recipe", allowsMutation: false,
                 candidates: [try candidate(failed, in: snapshot), try candidate(correct, in: snapshot)])
        #expect(result.status == .read)
        #expect(script.requests.count == 2)
        #expect(script.requests[1].declarations.first?.path == correct)
        #expect(script.requests[1].declarations.contains { $0.path == failed })
        #expect(script.requests[1].feedback.contains("Member resolution failed"))
    }

    @Test func fullNomenclatureIsAvailableWithoutRuntimeSelection() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let servings = ["Servings"]
        let metadata = try #require(snapshot.semanticIndex.description(for: servings))
        let text = SBJJSONSchemaStructuralEncoding().encodeValue(metadata)
        #expect(text.contains("The structural constraint is 1 through 24"))
        let path = ["Garnish Choices", "*", "Quantity"]
        let script = Script([.init(action: .readDescription, path: path, selectors: [], value: "", detail: "")])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "What does garnish quantity mean?", domain: "Recipe", allowsMutation: false,
                 candidates: [try candidate(path, in: snapshot)])
        #expect(result.status == .read)
        #expect(result.evidence.contains("nomenclature"))
        #expect(result.path == path)
        let request = SBJAIInterpretationRequest(expression: "Explain portions", domain: "Recipe", allowsMutation: false,
            index: snapshot.semanticIndex, candidates: [try candidate(servings, in: snapshot)], declarationLimit: 1)
        #expect(request.declarations.first?.descriptions.contains { $0.contains("The structural constraint is 1 through 24") } == true)
        #expect(try request.prompt(declarations: request.declarations).contains("detailsExcerpt"))
    }

    @Test func malformedInterpretationsCannotExceedAttemptBudget() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let invalid = SBJAIReasoningDecision(action: .readValue, path: ["Invented"], selectors: [], value: "", detail: "")
        let script = Script(Array(repeating: invalid, count: 5))
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Find unknown value", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .unresolved)
        #expect(outcome.attempts.count == 3)
        #expect(script.requests.count == 3)
    }

    @Test func presenceUsesActualOptionalState() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        for (path, answer) in [(["Optional Garnish"], "Absent."), (["Optional Servings"], "Present."), (["Optional Ingredient Batch"], "Present.")] {
            let script = Script([.init(action: .presence, path: path, selectors: [], value: "Made up", detail: "")])
            let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
                .run(expression: "Is it present?", domain: "Recipe", allowsMutation: false, candidates: [try candidate(path, in: snapshot)])
            #expect(outcome.status == .read)
            #expect(outcome.directAnswer == "\(path.joined(separator: " / ")): \(answer)")
        }
    }

    private final class DeferredMutation: SBJAIGuidedMutationExtraction {
        var evidence: String?
        var resolvedPath: [String]?
        let onExtract: @MainActor () -> Void
        init(onExtract: @escaping @MainActor () -> Void) { self.onExtract = onExtract }
        func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
            try await interpretForExecution(request)
        }
        func interpretForExecution(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
            .init(action: .mutateValue, path: ["Servings"], selectors: [], value: "", detail: "Increase servings")
        }
        func replacementForExecution(_ request: SBJAIInterpretationRequest, decision: SBJAIReasoningDecision,
                                     resolvedPath: [String], currentEvidence: String) async throws -> String {
            self.evidence = currentEvidence
            self.resolvedPath = resolvedPath
            onExtract()
            return "8"
        }
    }

    @Test func deferredReplacementUsesResolvedEvidenceAndChecksStaleness() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        for becomesStale in [false, true] {
            var current = true
            var staged = 0
            let strategy = DeferredMutation(onExtract: { if becomesStale { current = false } })
            let workflow = SBJAIGuidedExecution(snapshot: snapshot, strategy: strategy, matching: SBJAILexicalSemanticMatching(),
                encoding: SBJJSONSchemaStructuralEncoding(), isCurrent: { current }, stageMutation: { path, value in
                    #expect(path == ["Servings"])
                    #expect(value == "8")
                    staged += 1
                    return .init(id: "test", changes: [.init(field: "Servings", oldValue: "4", proposedValue: value)])
                }, maxAttempts: 3)
            let outcome = try await workflow.run(expression: "Double servings", domain: "Recipe", allowsMutation: true, candidates: [])
            #expect(strategy.evidence == "value: 4")
            #expect(strategy.resolvedPath == ["Servings"])
            #expect(outcome.status == (becomesStale ? .stale : .proposal))
            #expect(staged == (becomesStale ? 0 : 1))
        }
    }

    @Test func expiredRequestStopsBeforeInterpretationOrMutation() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([.init(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "")])
        var staged = 0
        let executor = workflow(snapshot, script, current: { true }, stage: { _, _ in
            staged += 1
            return .init(id: "test", changes: [])
        })
        do {
            _ = try await SBJAIGuidedDeadline.$deadline.withValue(ContinuousClock.now.advanced(by: .seconds(-1))) {
                try await executor.run(expression: "Set servings to eight", domain: "Recipe", allowsMutation: true, candidates: [])
            }
            Issue.record("Expired request executed")
        } catch is SBJAIGuidedDeadline.Expired {
            #expect(script.requests.isEmpty)
            #expect(staged == 0)
        }
    }

    @Test func staleSnapshotStopsBeforeInterpretation() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([])
        let outcome = try await workflow(snapshot, script, current: { false }, stage: nil)
            .run(expression: "Recipe name?", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .stale)
        #expect(script.requests.isEmpty)
    }
}
#endif
