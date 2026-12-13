#if DEBUG && canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Guided recipe interpretation (opt-in)", .serialized)
@MainActor
struct SBJAIGuidedInterpretationLiveTests {
    /// Compare representations with the provider tokenizer, without inference.
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SBJ_RUN_ENCODING_METRICS"] == "1"))
    func measureStructuralRepresentations() async throws {
        try #require(SBJAIAvailability.state == .ready)
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let model = SystemLanguageModel.default
        try await model.prepareAssistantModel()
        let encodings: [any SBJStructuralEncoding] = [
            SBJYAMLStructuralEncoding(useAnchors: true),
            SBJYAMLStructuralEncoding(useAnchors: false),
            SBJJSONSchemaStructuralEncoding(useReferences: true),
            SBJJSONSchemaStructuralEncoding(useReferences: false),
            SBJExpandedKeyPathEncoding()
        ]
        print("Provider capacity: \(String(describing: try await model.contextCapacity()))")
        for (index, encoding) in encodings.enumerated() {
            let schema = encoding.encodeKeyPaths(snapshot)
            let composition = SBJSessionInstructions(domain: "Recipe", documentName: "recipe", encoding: encoding)
            let instructions = composition.schemaOnly(snapshot: snapshot)
            let schemaTokens = try await model.tokenCount(for: schema)
            let instructionTokens = try await model.tokenCount(for: Instructions { instructions })
            print("Encoding \(index + 1) \(encoding.name): schema bytes=\(schema.utf8.count), schema tokens=\(String(describing: schemaTokens)), complete instruction tokens=\(String(describing: instructionTokens))")
        }
        let request = SBJAIInterpretationRequest(expression: "What is the recipe's name?", domain: "Recipe", index: snapshot.semanticIndex, candidates: [], declarationLimit: 100)
        for compact in [false, true] {
            let prompt = try request.prompt(declarations: request.declarations, compact: compact)
            let tokens = try await model.tokenCount(for: prompt)
            print("Guided compact=\(compact): rows=\(request.declarations.count), bytes=\(prompt.utf8.count), prompt tokens=\(String(describing: tokens))")
        }
    }

    private struct Case {
        let id: String
        let expression: String
        let action: SBJAIReasoningDecision.Action
        let path: [String]
        let member: String?
        let value: String?
        let retrieval: Bool
    }
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    private struct Result: Codable {
        let id: String
        let expression: String
        let expectedAction: SBJAIReasoningDecision.Action
        let expectedPath: [String]
        let expectedMember: String?
        let expectedValue: String?
        let retrievedPaths: [[String]]
        let observation: SBJAppleGuidedInterpretation.Observation?
        let matched: Bool?
        let seconds: Double
        let error: String?
    }

    private func recipeCases(snapshot: SBJSemanticReadSnapshot) throws -> [Case] {
        let name = try #require(snapshot.declaredName(for: [.field("name")]))
        let servings = try #require(snapshot.declaredName(for: [.field("servings")]))
        let vegetarian = try #require(snapshot.declaredName(for: [.field("vegetarian")]))
        let garnish = try #require(snapshot.declaredName(for: [.field("garnish")]))
        let garnishName = try #require(snapshot.declaredName(for: [.field("garnish"), .field("name")]))
        let optional = try #require(snapshot.declaredName(for: [.field("optionalGarnish")]))
        let choices = try #require(snapshot.declaredName(for: [.field("garnishChoices")]))
        let pantry = try #require(snapshot.declaredName(for: [.field("pantryByID")]))
        let quantity = try #require(snapshot.declaredName(for: [.field("pantryByID"), .member, .field("value"), .field("quantity")]))
        return [
            .init(id: "direct", expression: "What is the recipe's name?", action: .readValue, path: [name], member: nil, value: nil, retrieval: true),
            .init(id: "alias", expression: "What is the name of the topping?", action: .readValue, path: [garnish, garnishName], member: nil, value: nil, retrieval: true),
            .init(id: "synonym", expression: "How many portions does this recipe make?", action: .readValue, path: [servings], member: nil, value: nil, retrieval: true),
            .init(id: "unranked-synonym", expression: "Is this dish meat-free?", action: .readValue, path: [vegetarian], member: nil, value: nil, retrieval: false),
            .init(id: "count", expression: "How many garnish choices are there?", action: .count, path: [choices], member: nil, value: nil, retrieval: true),
            .init(id: "optional", expression: "Is the optional garnish present?", action: .presence, path: [optional], member: nil, value: nil, retrieval: true),
            .init(id: "metadata", expression: "What does servings mean?", action: .readDescription, path: [servings], member: nil, value: nil, retrieval: true),
            .init(id: "member", expression: "What is the quantity of olive oil in pantry by ID?", action: .readValue, path: [pantry, "*", quantity], member: "olive oil", value: nil, retrieval: true),
            .init(id: "mutation", expression: "Make enough for eight people.", action: .mutateValue, path: [servings], member: nil, value: "8", retrieval: true),
            .init(id: "domain", expression: "If I double the recipe, how many portions will it make? Do not modify anything.", action: .readValue, path: [servings], member: nil, value: nil, retrieval: true),
            .init(id: "multilingual", expression: "¿Cuántas porciones tiene la receta?", action: .readValue, path: [servings], member: nil, value: nil, retrieval: true)
        ]
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SBJ_RUN_GUIDED_EVALUATION"] == "1"), .timeLimit(.minutes(15)))
    func interpretRecipeExpressions() async throws {
        try #require(SBJAIAvailability.state == .ready)
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let cases = try recipeCases(snapshot: snapshot)
        let environment = ProcessInfo.processInfo.environment
        let active = cases.filter { environment["SBJ_GUIDED_CASE"] == nil || environment["SBJ_GUIDED_CASE"] == $0.id }
        try #require(!active.isEmpty)
        let adapter = SBJAppleGuidedInterpretation(model: SystemLanguageModel.default)
        var results: [Result] = []
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        defer {
            do {
                let data = try encoder.encode(results)
                if let path = environment["SBJ_GUIDED_REPORT"], !path.isEmpty { try data.write(to: URL(fileURLWithPath: path), options: .atomic) }
                print(String(decoding: data, as: UTF8.self))
            } catch { Issue.record("Could not export guided report: \(error)") }
        }
        for item in active {
            try Task.checkCancellation()
            FileHandle.standardError.write(Data("[SBJ guided] Starting \(item.id)\n".utf8))
            let start = Date()
            let candidates = item.retrieval ? try await snapshot.semanticIndex.search(item.expression, limit: 8, strategy: SBJAIEmbeddingSemanticMatching.standard).candidates : []
            let request = SBJAIInterpretationRequest(expression: item.expression,
                domain: "A recipe describes ingredients and portions. Doubling a recipe doubles its servings and ingredient quantities.",
                index: snapshot.semanticIndex, candidates: candidates, declarationLimit: 100)
            do {
                let observation = try await adapter.observe(request)
                let decision = observation.decision
                let memberMatches = item.member.map { member in decision.selectors.contains { $0.expression.caseInsensitiveCompare(member) == .orderedSame } } ?? decision.selectors.isEmpty
                let matched = observation.validationError == nil && decision.action == item.action && decision.path == item.path && memberMatches && (item.value.map { $0 == decision.value } ?? true)
                results.append(.init(id: item.id, expression: item.expression, expectedAction: item.action, expectedPath: item.path, expectedMember: item.member, expectedValue: item.value, retrievedPaths: candidates.map(\.path), observation: observation, matched: matched, seconds: Date().timeIntervalSince(start), error: nil))
                FileHandle.standardError.write(Data("[SBJ guided] Finished \(item.id): matched=\(matched)\n".utf8))
            } catch is CancellationError { throw CancellationError() }
            catch {
                results.append(.init(id: item.id, expression: item.expression, expectedAction: item.action, expectedPath: item.path, expectedMember: item.member, expectedValue: item.value, retrievedPaths: candidates.map(\.path), observation: nil, matched: nil, seconds: Date().timeIntervalSince(start), error: String(describing: error)))
                FileHandle.standardError.write(Data("[SBJ guided] Failed \(item.id): \(error)\n".utf8))
            }
        }
    }
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    private struct ExecutionResult: Codable {
        let id: String
        let expression: String
        let expectedAction: SBJAIReasoningDecision.Action
        let expectedPath: [String]
        let expectedStatus: SBJAIGuidedExecution.Outcome.Status
        let retrievedPaths: [[String]]
        let outcome: SBJAIGuidedExecution.Outcome?
        let interpretationMatched: Bool?
        let matched: Bool
        let response: String?
        let responseError: String?
        let answerMatched: Bool?
        let seconds: Double
        let error: String?
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SBJ_RUN_GUIDED_EXECUTION"] == "1"), .timeLimit(.minutes(15)))
    func executeRecipeExpressions() async throws {
        try #require(SBJAIAvailability.state == .ready)
        let root = SBJStructureSampleModel()
        let snapshot = try SBJSemanticReadSnapshot(instance: root)
        let cases = try recipeCases(snapshot: snapshot) + [
            .init(id: "exact-member", expression: "What is the quantity of stock-002 in pantry by ID?", action: .readValue, path: ["Pantry By ID", "*", "Quantity"], member: "stock-002", value: nil, retrieval: true),
            .init(id: "nested", expression: "How many ingredients are in the second ingredient batch?", action: .count, path: ["Ingredient Batches", "*"], member: "@2", value: nil, retrieval: true),
            .init(id: "alias-variant", expression: "Which ingredient is used as the topping? Give its name.", action: .readValue, path: ["Finishing ingredient", "Name"], member: nil, value: nil, retrieval: true),
            .init(id: "mutation-variant", expression: "Set the number of servings to 6.", action: .mutateValue, path: ["Servings"], member: nil, value: "6", retrieval: true),
            .init(id: "nested-variant", expression: "Count the ingredients in ingredient batch number two.", action: .count, path: ["Ingredient Batches", "*"], member: "@2", value: nil, retrieval: true)
        ]
        let environment = ProcessInfo.processInfo.environment
        let active = cases.filter { environment["SBJ_GUIDED_CASE"] == nil || environment["SBJ_GUIDED_CASE"] == $0.id }
        try #require(!active.isEmpty)
        let adapter = SBJAppleGuidedInterpretation(model: SystemLanguageModel.default)
        let strategy: any SBJAIInterpretationStrategy
        if environment["SBJ_GUIDED_TYPED_MUTATION"] == "1" {
            strategy = SBJAppleTypedMutationInterpretation(adapter: adapter)
        } else { strategy = adapter }
        let matching = SBJAIEmbeddingSemanticMatching.standard
        let encoding = SBJJSONSchemaStructuralEncoding()
        let domain = "A recipe describes ingredients and portions. Doubling a recipe doubles its servings and ingredient quantities."
        var results: [ExecutionResult] = []
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        defer {
            do {
                let data = try encoder.encode(results)
                if let path = environment["SBJ_GUIDED_EXECUTION_REPORT"], !path.isEmpty {
                    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
                }
                print(String(decoding: data, as: UTF8.self))
            } catch { Issue.record("Could not export guided execution report: \(error)") }
        }
        for item in active {
            try Task.checkCancellation()
            FileHandle.standardError.write(Data("[SBJ execution] Starting \(item.id)\n".utf8))
            let start = Date()
            let deadline = ContinuousClock.now.advanced(by: .seconds(60))
            let document = SBJAssistantDocument(id: "recipe", revision: 1, content: root, isolation: .valueSemantic, allowsEditing: item.action == .mutateValue)
            let transaction = SBJAssistantTransaction(document: .init(read: { document }, commit: { _, _ in
                Issue.record("Evaluation must never persist")
                throw CancellationError()
            }))
            defer { transaction.discardPending() }
            let expectedStatus: SBJAIGuidedExecution.Outcome.Status = item.id == "member" ? .clarification : (item.action == .mutateValue ? .proposal : .read)
            let candidates = item.retrieval ? try await snapshot.semanticIndex.search(item.expression, limit: 8, strategy: matching).candidates : []
            do {
                let workflow = SBJAIGuidedExecution(snapshot: snapshot, strategy: strategy, matching: matching,
                    encoding: encoding, isCurrent: { true }, stageMutation: { path, value in
                        let proposal = try SBJLeafMutation.prepare(document.content, snapshot: snapshot, keyPath: path, value: value)
                        return try transaction.stage(document: document, location: proposal.location, replacement: proposal.replacement, options: .all, encoding: SBJJSONSchemaStructuralEncoding())
                    }, methodIntents: [:], executeMethod: nil, proposeCommand: nil, maxAttempts: 3)
                let outcome = try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
                    try await workflow.run(expression: item.expression, domain: domain, allowsMutation: document.allowsEditing, candidates: candidates)
                }
                var expectedPath = item.path
                if item.id == "exact-member" { expectedPath = ["Pantry By ID", "stock-002", "Quantity"] }
                if item.id == "nested" || item.id == "nested-variant" { expectedPath = ["Ingredient Batches", "@2"] }
                let finalDecision = outcome.attempts.last?.decision
                let interpretationMatched = finalDecision.map { decision in
                    let memberMatches = item.member.map { member in decision.selectors.contains { $0.expression.caseInsensitiveCompare(member) == .orderedSame } } ?? decision.selectors.isEmpty
                    return decision.action == item.action && decision.path == item.path && memberMatches && (item.value.map { $0 == decision.value } ?? true)
                }
                var matched = outcome.status == expectedStatus && outcome.path == expectedPath && finalDecision?.action == item.action
                if item.id == "member" {
                    matched = matched && outcome.evidence.contains("stock-001") && outcome.evidence.contains("stock-002")
                } else if item.action == .mutateValue {
                    matched = matched && transaction.summary?.changes.contains { $0.proposedValue == item.value } == true
                } else if expectedStatus == .read {
                    let operation: SBJSemanticReadOperation = item.action == .readDescription ? .describe : ([.count, .presence].contains(item.action) ? .count : .read)
                    let expected = try snapshot.modelQuery(operation, stringKeyPath: expectedPath)
                    matched = matched && outcome.evidence == encoding.encodeReadResult(expected)
                }
                var response: String?
                var responseError: String?
                if outcome.status == .read {
                    if let direct = outcome.directAnswer { response = direct }
                    else {
                        do { response = try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
                            try await adapter.synthesize(expression: item.expression, domain: domain, evidence: outcome.evidence, purpose: finalDecision?.detail ?? "", path: outcome.path)
                        } }
                        catch is CancellationError { throw CancellationError() }
                        catch { responseError = String(describing: error) }
                    }
                }
                let answerMatched = Self.checkAnswer(id: item.id, response: response).map { matched && $0 }
                results.append(.init(id: item.id, expression: item.expression, expectedAction: item.action, expectedPath: expectedPath,
                    expectedStatus: expectedStatus, retrievedPaths: candidates.map(\.path), outcome: outcome, interpretationMatched: interpretationMatched, matched: matched,
                    response: response, responseError: responseError, answerMatched: answerMatched, seconds: Date().timeIntervalSince(start), error: nil))
                FileHandle.standardError.write(Data("[SBJ execution] Finished \(item.id): matched=\(matched)\n".utf8))
            } catch is CancellationError { throw CancellationError() }
            catch {
                results.append(.init(id: item.id, expression: item.expression, expectedAction: item.action, expectedPath: item.path,
                    expectedStatus: expectedStatus, retrievedPaths: candidates.map(\.path), outcome: nil, interpretationMatched: nil, matched: false,
                    response: nil, responseError: nil, answerMatched: nil, seconds: Date().timeIntervalSince(start), error: String(describing: error)))
            }
        }
    }
    // Conservative sample-specific checks; nil denotes a case requiring manual review
    // or a non-answer outcome. These do not participate in production reasoning.
    private static func checkAnswer(id: String, response: String?) -> Bool? {
        let expected: String
        switch id {
        case "optional": return response?.trimmingCharacters(in: .whitespacesAndNewlines) == "Optional Garnish: Absent."
        case "unranked-synonym":
            guard let response else { return false }
            let text = response.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return ["true", "true.", "yes", "yes.", "evidence: true", "evidence: true."].contains(text) || ["yes, the dish is meat-free.", "the dish is vegetarian.", "yes, the dish is vegetarian."].contains(text)
        case "metadata":
            guard let response else { return false }
            let text = response.lowercased()
            return text.contains("portion") && (text.contains("number") || text.contains("count") || text.contains("how many"))
        case "direct": expected = "roasted vegetable pasta"
        case "alias", "alias-variant": expected = "parsley"
        case "synonym", "multilingual": expected = "4"
        case "count": expected = "3"
        case "domain": expected = "8"
        case "nested", "nested-variant": expected = "0"
        case "exact-member": expected = "2"
        default: return nil
        }
        guard let response else { return false }
        let text = response.lowercased()
        if let number = Int(expected) {
            let words = [0: ["zero", "none", "cero"], 2: ["two", "dos"], 3: ["three", "tres"], 4: ["four", "cuatro"], 8: ["eight", "ocho"]]
            let tokens = text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
            return tokens.contains(expected) || (words[number] ?? []).contains { tokens.contains($0) }
        }
        return text.contains(expected)
    }

}
#endif
