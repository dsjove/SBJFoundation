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
        .init(snapshot: snapshot, strategy: script, matching: SBJAINoSemanticMatching(),
              encoding: SBJJSONSchemaStructuralEncoding(), isCurrent: current, stageMutation: stage, methodIntents: [:], executeMethod: nil, proposeCommand: nil, maxAttempts: 3)
    }
    // Isolate execution from retrieval: provide the declaration the scripted model selects.
    private func candidate(_ path: [String], in snapshot: SBJSemanticReadSnapshot, address: [String]? = nil) throws -> SBJAISemanticIndex.Candidate {
        let entry = try #require(snapshot.semanticIndex.entries.first { $0.path == path })
        return .init(path: entry.path, memberPositions: entry.memberPositions, kind: entry.kind,
                     optionalDepth: entry.declaration?.optionalDepth, writable: nil, score: 1, lexical: 0, embedding: nil, address: address)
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
            .run(expression: "Olive oil quantity?", domain: "Recipe", allowsMutation: false, candidates: [try candidate(["Pantry By ID", "*", "Quantity"], in: snapshot, address: ["Pantry By ID", "stock-001", "Quantity"]),
                             try candidate(["Pantry By ID", "*", "Quantity"], in: snapshot, address: ["Pantry By ID", "stock-002", "Quantity"])])
        #expect(outcome.status == .clarification)
        #expect(outcome.evidence.contains("stock-001"))
        #expect(outcome.evidence.contains("stock-002"))
        #expect(script.requests.first?.runtimeMemberMatches.filter { $0.collectionPath == ["Pantry By ID"] }.count == 2)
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
    @Test func explicitInspectionRetainsParentAndDeclaredMetadata() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let path = ["Servings"]
        let script = Script([
            .init(action: .inspectStructure, path: path, selectors: [], value: "", detail: "0"),
            .init(action: .readValue, path: path, selectors: [], value: "", detail: "")
        ])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "任意の質問", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(result.status == .read)
        #expect(result.path == path)
        let request = try #require(script.requests.last)
        let retained = request.declarations.filter { request.isRequired($0) }
        #expect(retained.map(\.path) == [path])
        let prompt = try request.prompt(declarations: retained, compact: true)
        #expect(prompt.contains("typeName"))
        #expect(prompt.contains("The number of portions"))
        #expect(prompt.contains("between 1 and 24"))
        #expect(prompt.contains("metadataPartial"))
        #expect(request.reducingProjection(retained, by: 1) == retained)
    }

    @Test func discoveryPagesContinueWithoutAutomaticHints() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([
            .init(action: .inspectStructure, path: [], selectors: [], value: "", detail: "0"),
            .init(action: .inspectStructure, path: [], selectors: [], value: "", detail: "4"),
            .init(action: .respond, path: [], selectors: [], value: "", detail: "Done")
        ])
        let members = try await SBJAIRuntimeMemberIndex.build(snapshot: snapshot)
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "stock-001", domain: "Recipe", allowsMutation: false, candidates: [],
                 conversation: .init(), memberIndex: members, automaticHints: false)
        #expect(outcome.status == .response)
        #expect(script.requests.count == 3)
        #expect(script.requests[0].runtimeMemberMatches.isEmpty)
        #expect(script.requests[0].rankedAddresses.isEmpty)
        #expect(script.requests[1].feedback.contains("nextOffset: 4"))
        #expect(script.requests[1].exchange?.kind == .structurePage)
        #expect(script.requests[1].exchange?.page?.nextOffset == 4)
        #expect(script.requests[2].exchange?.page?.offset == 4)
        #expect(script.requests[2].feedback.contains("offset 4"))
        #expect(script.requests[1].declarations.filter { script.requests[1].isRequired($0) }.count == 4)
    }

    @Test func memberDiscoveryAndReadWithoutSemanticRetrieval() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let path = ["Pantry By ID", "*", "Quantity"]
        let script = Script([
            .init(action: .discoverMembers, path: ["Pantry By ID"], selectors: [], value: "", detail: "0"),
            .init(action: .readValue, path: path, selectors: [.init(position: 2, expression: "stock-002", exactKey: true)], value: "", detail: "")
        ])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "任意の質問", domain: "Recipe", allowsMutation: false,
                 candidates: [try candidate(path, in: snapshot)])
        #expect(outcome.status == .read)
        #expect(outcome.path == ["Pantry By ID", "stock-002", "Quantity"])
        #expect(outcome.evidence == "value: 2")
        #expect(script.requests.first?.runtimeMemberMatches.isEmpty == true)
        #expect(script.requests.last?.feedback.contains("stock-002") == true)
        #expect(script.requests.last?.feedback.contains("stock-001") == true)
        #expect(script.requests.last?.exchange?.kind == .memberPage)
        #expect(script.requests.last?.exchange?.page?.members?.contains { $0.key == "stock-002" } == true)
    }

    @Test func mutationStagesExistingTransactionWithoutPersistence() async throws {
        let document = SBJAssistantDocument(id: "recipe", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        let snapshot = try SBJSemanticReadSnapshot(instance: document.content)
        let transaction = SBJAssistantTransaction(document: .init(read: { document }, commit: { _, _ in
            Issue.record("Unexpected persistence")
            throw CancellationError()
        }))
        let script = Script([.init(action: .mutateValue, path: ["Servings"], selectors: [], value: "8", detail: "")])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: { path, value in
            let proposal = try SBJLeafMutation.prepare(document.content, snapshot: snapshot, keyPath: path, value: value)
            return try transaction.stage(document: document, location: proposal.location, replacement: proposal.replacement, options: .all, encoding: SBJJSONSchemaStructuralEncoding())
        }).run(expression: "Set servings to eight", domain: "Recipe", allowsMutation: true, candidates: [])
        #expect(outcome.status == .proposal)
        #expect(transaction.canApprove)
        #expect(transaction.summary?.changes.contains { $0.field == "Servings" && $0.proposedValue == "8" } == true)
        #expect(document.content.servings != 8)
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
        #expect(script.requests[1].feedback.contains("No semantic candidates"))
    }

    @Test func candidateRetrievalDoesNotDetermineMeaning() async throws {
        var model = SBJStructureSampleModel()
        model.substitutions["stock-002"] = "Another meaning"
        let snapshot = try SBJSemanticReadSnapshot(instance: model)
        let member = ["Pantry By ID", "stock-002", "Quantity"]
        let template = ["Pantry By ID", "*", "Quantity"]
        for expression in ["What is stock-002’s quantity?", "stock-002", "stock-002 の数量"] {
            let script = Script([.init(action: .readValue, path: ["Servings"], selectors: [], value: "", detail: "", responseMode: .direct)])
            let result = try await workflow(snapshot, script, current: { true }, stage: nil)
                .run(expression: expression, domain: "Recipe", allowsMutation: false, candidates: [
                    try candidate(template, in: snapshot, address: member),
                    try candidate(["Substitutions", "*"], in: snapshot, address: ["Substitutions", "stock-002"])])
            let request = try #require(script.requests.first)
            #expect(request.declarations.contains { $0.address == member })
            #expect(request.declarations.contains { $0.address == ["Servings"] })
            #expect(request.runtimeMemberMatches.contains { $0.collectionPath == ["Substitutions"] })
            #expect(result.status == .read)
            #expect(result.path == ["Servings"])
            // Both a pathless response and a different valid address are
            // structurally legal. The provider owns semantic correctness.
            try request.validate(.init(action: .respond, path: [], selectors: [], value: "", detail: "Response"), visible: request.declarations)
            let id = try #require(request.declarations.firstIndex { $0.address == member }) + 1
            let decision = try request.numberedDecision(action: .readValue, declarationID: id,
                members: [], value: "", detail: "", responseMode: .direct, visible: request.declarations)
            #expect(decision.path == template)
            #expect(decision.selectedAddress == member)
            #expect(decision.selectors == [.init(position: 2, expression: "stock-002", exactKey: true)])
            #expect(try request.selectionPositions(action: .readValue, declarationID: id, visible: request.declarations).isEmpty)
            try request.validate(decision, visible: request.declarations)
            let wrongBinding = SBJAIReasoningDecision(action: .readValue, path: template,
                selectors: [.init(position: 2, expression: "stock-001", exactKey: true)], value: "", detail: "", selectedAddress: member)
            #expect(throws: SBJAIInterpretationError.invalidSelectors) {
                try request.validate(wrongBinding, visible: request.declarations)
            }
        }
    }

    @Test func duplicateNamesRemainSeparateSelectableAddresses() async throws {
        var model = SBJStructureSampleModel()
        model.pantryByKey["stock-002"] = .init(name: "Flour", quantity: 9)
        model.pantryByID["Finishing ingredient"] = .init(name: "Flour", quantity: 9)
        let snapshot = try SBJSemanticReadSnapshot(instance: model)
        let script = Script([.init(action: .requestClarification, path: [], selectors: [], value: "", detail: "Which address?")])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "stock-002 quantity", domain: "Recipe", allowsMutation: false, candidates: [
                try candidate(["Pantry By ID", "*", "Quantity"], in: snapshot, address: ["Pantry By ID", "stock-002", "Quantity"]),
                try candidate(["Pantry By Key", "*", "Quantity"], in: snapshot, address: ["Pantry By Key", "stock-002", "Quantity"])])
        let request = try #require(script.requests.first)
        #expect(request.declarations.contains { $0.address == ["Pantry By ID", "stock-002", "Quantity"] })
        #expect(request.declarations.contains { $0.address == ["Pantry By Key", "stock-002", "Quantity"] })
        #expect(result.status == .clarification)
        #expect(script.requests.count == 1)
        let other = Script([.init(action: .requestClarification, path: [], selectors: [], value: "", detail: "Which address?")])
        _ = try await workflow(snapshot, other, current: { true }, stage: nil)
            .run(expression: "Finishing ingredient quantity", domain: "Recipe", allowsMutation: false, candidates: [
                try candidate(["Finishing ingredient", "Quantity"], in: snapshot),
                try candidate(["Pantry By ID", "*", "Quantity"], in: snapshot, address: ["Pantry By ID", "Finishing ingredient", "Quantity"])])
        let otherRequest = try #require(other.requests.first)
        #expect(otherRequest.declarations.contains { $0.address == ["Finishing ingredient", "Quantity"] })
        #expect(otherRequest.declarations.contains { $0.address == ["Pantry By ID", "Finishing ingredient", "Quantity"] })
    }

    @Test func realizedKeysUseTheSameSemanticWeightsAndConcreteProviderAddress() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let index = snapshot.guidedSemanticIndex
        let members = SBJAIRuntimeMemberIndex(snapshot: snapshot)
        let expression = "stocck-002 quantity"
        let addresses = members.addresses(matches: members.members.filter { $0.key == "stock-002" }, index: index)
        let template = ["Pantry By ID", "*", "Quantity"]
        let path = ["Pantry By ID", "stock-002", "Quantity"]
        let concrete = try #require(addresses.first { $0.entry.path == path })
        #expect(concrete.template.path == template)
        #expect(concrete.entry.memberPositions.isEmpty)
        #expect(concrete.entry.ancestorNames.contains("stock-002"))
        #expect(concrete.entry.ancestorNames.contains("Olive oil"))
        let equivalent = SBJAISemanticIndex.Entry(path: path, memberPositions: [], primaryName: concrete.entry.primaryName,
            aliases: concrete.entry.aliases, sourceName: concrete.entry.sourceName, ancestorComponents: concrete.entry.ancestorComponents,
            descriptions: concrete.entry.descriptions, kind: concrete.entry.kind, declaration: concrete.entry.declaration)
        #expect(concrete.entry.searchText == equivalent.searchText)
        let matching = SBJTestSemanticMatching(paths: [path])
        let scores = try await matching.scores(query: expression, entries: [concrete.entry, equivalent, concrete.template])
        #expect(scores[0].total == scores[1].total)
        #expect(scores[0].total > scores[2].total)
        let result = try await index.search(expression, limit: 20, strategy: matching, addresses: addresses)
        #expect(result.candidates.contains { $0.path == template && $0.address == path })
        let selected = SBJAIReasoningDecision(action: .readValue, path: template,
            selectors: [.init(position: 2, expression: "stock-002", exactKey: true)], value: "", detail: "", responseMode: .direct, selectedAddress: path)
        let script = Script([selected])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: expression, domain: "Recipe", allowsMutation: false, candidates: result.candidates)
        let request = try #require(script.requests.first)
        #expect(request.declarations.contains { $0.address == path })
        #expect(try request.prompt(declarations: request.declarations).contains(#"["Pantry By ID","stock-002","Quantity"]"#))
        #expect(outcome.path == path)
        #expect(outcome.directAnswer == "Pantry By ID / stock-002 / Quantity: value: 2")
    }

    @Test func removedHistoricalAddressIsDataAndExactKeyCannotRebind() async throws {
        var model = SBJStructureSampleModel()
        let removedValue = model.pantryByID.removeValue(forKey: "stock-002")
        let removed = try #require(removedValue)
        model.pantryByID["new-stock"] = removed
        // Same old key as another member's display title must not substitute.
        model.pantryByID["replacement"] = .init(name: "stock-002", quantity: 9)
        let snapshot = try SBJSemanticReadSnapshot(instance: model)
        let template = ["Pantry By ID", "*", "Quantity"]
        let address = ["Pantry By ID", "stock-002", "Quantity"]
        let script = Script([.init(action: .mutateValue, path: template,
            selectors: [.init(position: 2, expression: "stock-002", exactKey: true)], value: "7", detail: "")])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: { _, _ in
            Issue.record("Stale exact key must not stage a mutation")
            return .init(id: "unexpected", changes: [])
        }).run(expression: "new-stock", domain: "Recipe", allowsMutation: true, candidates: [], conversation: quantityHistory())
        let request = try #require(script.requests.first)
        #expect(request.historicalAddresses.contains { $0.address == address && $0.availability == .unavailable })
        #expect(!request.declarations.contains { $0.address == address })
        #expect(outcome.status == .clarification)
        #expect(script.requests.count == 1)
    }

    @Test func runtimeIndexTraversesNestedCollectionsAndRespectsCurrentSnapshot() throws {
        var model = SBJStructureSampleModel()
        let snapshot = try SBJSemanticReadSnapshot(instance: model)
        let initial = SBJAIRuntimeMemberIndex(snapshot: snapshot)
        let template = ["Ingredient Batches", "*"]
        let parent = ["Ingredient Batches", "@1"]
        // The snapshot omits a redundant title when it equals the canonical key.
        // Compare explicit identifiers, not words extracted from an expression.
        guard case .keys(let keys) = try snapshot.modelQuery(.keys, stringKeyPath: parent) else {
            Issue.record("Expected member keys for the first ingredient batch")
            return
        }
        let carrot = try #require(keys.members.first { $0.key == "Carrot" || $0.title == "Carrot" })
        let nested = initial.members.filter { $0.collectionPath == template && ($0.key == "Carrot" || $0.title == "Carrot") }
        #expect(nested.count == 1)
        #expect(nested.first?.resolvedCollectionPath == parent)
        #expect(nested.first?.key == carrot.key)
        #expect(nested.first?.title == carrot.title)
        model.pantryByID.removeValue(forKey: "stock-002")
        let revised = SBJAIRuntimeMemberIndex(snapshot: try .init(instance: model))
        #expect(initial.members.contains { $0.key == "stock-002" && $0.collectionPath == ["Pantry By ID"] })
        #expect(!revised.members.contains { $0.key == "stock-002" && $0.collectionPath == ["Pantry By ID"] })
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
        let summary = "The number of portions the recipe is intended to make."
        let details = "The recipe makes between 1 and 24 portions."
        #expect(text.contains(summary))
        #expect(text.contains(details))
        let path = ["Garnish Choices", "*", "Quantity"]
        let script = Script([.init(action: .readDescription, path: path, selectors: [], value: "", detail: "")])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "What does garnish quantity mean?", domain: "Recipe", allowsMutation: false,
                 candidates: [try candidate(path, in: snapshot)])
        #expect(result.status == .read)
        #expect(result.evidence.contains("nomenclature"))
        #expect(result.path == path)
        let request = SBJAIInterpretationRequest(expression: "Explain portions", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [try candidate(servings, in: snapshot)], declarationLimit: 1)
        let declaration = try #require(request.declarations.first)
        #expect(declaration.path == servings)
        #expect(declaration.descriptions.contains(summary))
        #expect(declaration.descriptions.contains(details))
        #expect(try request.prompt(declarations: request.declarations).contains("detailsExcerpt"))
    }

    private func quantityHistory() -> SBJAIGuidedConversation {
        var history = SBJAIGuidedConversation()
        let path = ["Pantry By ID", "*", "Quantity"]
        let decision = SBJAIReasoningDecision(action: .readValue, path: path,
            selectors: [.init(position: 2, expression: "stock-002")], value: "", detail: "Unreliable generated purpose")
        history.append(id: UUID(), revision: 1, expression: "What is stock-002's quantity?", decision: decision,
                       path: ["Pantry By ID", "stock-002", "Quantity"], evidence: "value: 2", answer: "2", status: .read)
        return history
    }

    @Test func historicalAndFreshAddressesCoexistWithoutLanguageBinding() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let path = ["Pantry By ID", "*", "Quantity"]
        let address = ["Pantry By ID", "stock-002", "Quantity"]
        let decision = SBJAIReasoningDecision(action: .mutateValue, path: path,
            selectors: [.init(position: 2, expression: "stock-002", exactKey: true)], value: "7", detail: "", selectedAddress: address)
        let script = Script([decision])
        var staged = 0
        let result = try await workflow(snapshot, script, current: { true }, stage: { actual, value in
            #expect(actual == address)
            #expect(value == "7")
            staged += 1
            return .init(id: "test", changes: [.init(field: "Quantity", oldValue: "2", proposedValue: value)])
        }).run(expression: "stock-001", domain: "Recipe", allowsMutation: true,
               candidates: [try candidate(["Servings"], in: snapshot),
                            try candidate(path, in: snapshot, address: ["Pantry By ID", "stock-001", "Quantity"])], conversation: quantityHistory())
        #expect(result.status == .proposal)
        #expect(staged == 1)
        #expect(script.requests.count == 1)
        let request = try #require(script.requests.first)
        #expect(request.historicalAddresses.contains { $0.address == address && $0.availability == .current })
        #expect(request.declarations.contains { $0.address == ["Pantry By ID", "stock-001", "Quantity"] })
        #expect(request.declarations.contains { $0.address == address })
        let prompt = try request.prompt(declarations: request.declarations)
        #expect(prompt.contains("Historical address availability"))
        #expect(!prompt.contains("Unreliable generated purpose"))
        try request.validate(.init(action: .mutateValue, path: ["Servings"], selectors: [], value: "7", detail: ""), visible: request.declarations)
    }

    @Test func readOnlyMutationStopsAfterOneAttempt() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let address = ["Pantry By ID", "stock-002", "Quantity"]
        let decision = SBJAIReasoningDecision(action: .mutateValue, path: ["Pantry By ID", "*", "Quantity"],
            selectors: [.init(position: 2, expression: "stock-002", exactKey: true)], value: "7", detail: "", selectedAddress: address)
        let script = Script([decision, decision, decision])
        let result = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Change that to 7", domain: "Recipe", allowsMutation: false, candidates: [], conversation: quantityHistory())
        #expect(result.status == .denied)
        #expect(result.evidence == "Editing is not authorized for this document.")
        #expect(result.attempts.count == 1)
        #expect(script.requests.count == 1)
        #expect(result.evidencePresentation == nil)
        let request = try #require(script.requests.first)
        #expect(request.instructions.contains("mutateValue: propose a requested scalar replacement"))
        #expect(!request.instructions.contains("Do not select mutateValue or proposeMethod"))
        #expect(result.path == address)
        #expect(try request.prompt(declarations: request.declarations).contains(#"["Pantry By ID","stock-002","Quantity"]"#))
        #expect(result.attempts.first?.decision?.action == .mutateValue)
    }

    @Test func unauthorizedMethodIsInterpretedButNeverInvoked() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let method = try #require(snapshot.guidedSemanticIndex.entries.first { entry in
            snapshot.guidedSemanticIndex.method(for: entry.path)?.definition.sourceName == "scaleRecipe" && entry.memberPositions.isEmpty
        })
        let decision = SBJAIReasoningDecision(action: .proposeMethod, path: method.path, selectors: [], value: "[8]", detail: "")
        let script = Script([decision])
        let executor = SBJAIGuidedExecution(snapshot: snapshot, strategy: script, matching: SBJAINoSemanticMatching(),
            encoding: SBJJSONSchemaStructuralEncoding(), isCurrent: { true }, stageMutation: { _, _ in
                Issue.record("Unauthorized method must not stage a mutation")
                return .init(id: "unexpected", changes: [])
            }, methodIntents: [:], executeMethod: { _, _, _ in
                Issue.record("Unauthorized method must not invoke")
                return .init(evidence: "Unexpected", proposed: true)
            }, proposeCommand: nil, maxAttempts: 3)
        let candidate = SBJAISemanticIndex.Candidate(path: method.path, memberPositions: [], kind: "method", optionalDepth: nil, writable: nil, score: 1, lexical: 1, embedding: nil)
        let result = try await executor.run(expression: "Resize recipe to 8 servings", domain: "Recipe", allowsMutation: true, candidates: [candidate])
        #expect(result.status == .denied)
        #expect(result.path == method.path)
        #expect(script.requests.count == 1)
        #expect(result.evidencePresentation == nil)
        #expect(result.attempts.first?.decision?.action == .proposeMethod)
    }

    private final class RejectedMutation: SBJAIGuidedDiagnosticInterpretation {
        var calls = 0
        func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
            try await interpretForExecution(request)
        }
        func interpretForExecution(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
            calls += 1
            let decision = SBJAIReasoningDecision(action: .mutateValue, path: ["Servings"], selectors: [], value: "7", detail: "")
            throw SBJAIGuidedValidationFailure(decision: decision, reason: SBJAIInterpretationError.editingDisabled.rawValue, rawMembers: [])
        }
    }

    @Test func providerAuthorizationRejectionDoesNotRetry() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let strategy = RejectedMutation()
        let executor = SBJAIGuidedExecution(snapshot: snapshot, strategy: strategy, matching: SBJAINoSemanticMatching(),
            encoding: SBJJSONSchemaStructuralEncoding(), isCurrent: { true }, stageMutation: nil,
            methodIntents: [:], executeMethod: nil, proposeCommand: nil, maxAttempts: 3)
        let result = try await executor.run(expression: "Change servings to 7", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(result.status == .denied)
        #expect(result.attempts.count == 1)
        #expect(strategy.calls == 1)
        #expect(result.evidence == "Editing is not authorized for this document.")
    }

    @Test func historicalUnavailableSelectionCannotExecute() async throws {
        var model = SBJStructureSampleModel()
        model.pantryByID.removeValue(forKey: "stock-002")
        let snapshot = try SBJSemanticReadSnapshot(instance: model)
        let path = ["Pantry By ID", "*", "Quantity"]
        let address = ["Pantry By ID", "stock-002", "Quantity"]
        let script = Script([.init(action: .mutateValue, path: path,
            selectors: [.init(position: 2, expression: "stock-002", exactKey: true)], value: "7", detail: "", selectedAddress: address)])
        let result = try await workflow(snapshot, script, current: { true }, stage: { _, _ in
            Issue.record("Unavailable address must not stage a mutation")
            return .init(id: "test", changes: [])
        }).run(expression: "Change that to 7", domain: "Recipe", allowsMutation: true, candidates: [], conversation: quantityHistory())
        #expect(result.status == .clarification)
        #expect(result.attempts.count == 1)
        #expect(script.requests.count == 1)
    }

    @Test func productiveDiscoveryDoesNotConsumeRecoveryAllowance() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([
            .init(action: .inspectStructure, path: [], selectors: [], value: "", detail: "", pageOffset: 0),
            .init(action: .inspectStructure, path: [], selectors: [], value: "", detail: "", pageOffset: 4),
            .init(action: .inspectStructure, path: ["Servings"], selectors: [], value: "", detail: "", pageOffset: 0),
            .init(action: .inspectStructure, path: ["Name"], selectors: [], value: "", detail: "", pageOffset: 0),
            .init(action: .readValue, path: ["Name"], selectors: [], value: "", detail: "")
        ])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Any expression", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .read)
        #expect(outcome.attempts.count == 5)
        #expect(script.requests.dropFirst().allSatisfy { $0.exchange?.kind == .structurePage })
        let request = try #require(script.requests.last)
        let prompt = try request.prompt(declarations: request.declarations)
        #expect(prompt.contains("Previous actor exchange"))
        #expect(prompt.contains("structurePage"))
    }

    @Test func equivalentLegacyAndTypedOffsetsCannotRepeatWithoutProgress() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let script = Script([
            .init(action: .inspectStructure, path: [], selectors: [], value: "", detail: "0"),
            .init(action: .inspectStructure, path: [], selectors: [], value: "", detail: "", pageOffset: 0)
        ])
        let outcome = try await workflow(snapshot, script, current: { true }, stage: nil)
            .run(expression: "Any expression", domain: "Recipe", allowsMutation: false, candidates: [])
        #expect(outcome.status == .unresolved)
        #expect(outcome.evidence.contains("Repeated decision"))
        #expect(script.requests.count == 2)
    }

    @Test func typedPaginationRejectsConflictingOrNegativeArguments() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "Any expression", domain: "Recipe", index: snapshot.semanticIndex, candidates: [], declarationLimit: 100)
        for decision in [
            SBJAIReasoningDecision(action: .inspectStructure, path: [], selectors: [], value: "", detail: "", pageOffset: -1),
            SBJAIReasoningDecision(action: .inspectStructure, path: [], selectors: [], value: "", detail: "4", pageOffset: 0),
            SBJAIReasoningDecision(action: .readValue, path: ["Name"], selectors: [], value: "", detail: "", pageOffset: 1)
        ] {
            #expect(throws: SBJAIInterpretationError.invalidArguments) {
                try request.validate(decision, visible: request.declarations)
            }
        }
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
            let workflow = SBJAIGuidedExecution(snapshot: snapshot, strategy: strategy, matching: SBJAINoSemanticMatching(),
                encoding: SBJJSONSchemaStructuralEncoding(), isCurrent: { current }, stageMutation: { path, value in
                    #expect(path == ["Servings"])
                    #expect(value == "8")
                    staged += 1
                    return .init(id: "test", changes: [.init(field: "Servings", oldValue: "4", proposedValue: value)])
                }, methodIntents: [:], executeMethod: nil, proposeCommand: nil, maxAttempts: 3)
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
