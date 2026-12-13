#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

struct SBJAIInterpretationTests {
    @Test func compactProjectionPreservesIDsAndNavigationWithoutInterpretingLanguage() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "任意の質問", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 1000)
        let path = ["Pantry By ID", "*", "Quantity"]
        let leaf = try #require(request.declarations.first { $0.path == path })
        let parent = try #require(request.declarations.first { $0.path == ["Pantry By ID"] })
        let visible = [parent, leaf]
        let detailed = try request.prompt(declarations: visible)
        let compact = try request.prompt(declarations: visible, compact: true)
        #expect(compact.contains("任意の質問"))
        #expect(compact.contains("Root declarations:"))
        #expect(compact.contains(#""id":2"#))
        #expect(!compact.contains("Roasted Vegetable Pasta"))
        #expect(compact.utf8.count <= detailed.utf8.count)
        let reduced = request.reducingProjection(visible, by: 1)
        #expect(reduced.map(\.path) == [parent.path])
        let decision = try request.numberedDecision(action: .readValue, declarationID: 2,
            members: ["stock-002"], value: "", detail: "", visible: visible)
        #expect(decision.path == path)
        #expect(decision.selectors.first?.expression == "stock-002")
    }

    @Test func independentStructureIsNotRestrictedToRanking() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let vegetarian = try #require(snapshot.declaredName(for: [.field("vegetarian")]))
        let request = SBJAIInterpretationRequest(expression: "Is this dish meat-free?", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 100)
        #expect(request.rankedPaths.isEmpty)
        #expect(request.declarations.contains { $0.path == [vegetarian] })
        let decision = SBJAIReasoningDecision(action: .readValue, path: [vegetarian], selectors: [], value: "", detail: "")
        try request.validate(decision, visible: request.declarations)
        let prompt = try request.prompt(declarations: request.declarations)
        #expect(prompt.contains("meat-free"))
        #expect(!prompt.contains("Roasted Vegetable Pasta"))
        #expect(request.instructions.contains("Recipe"))
    }

    @Test func historicalReferenceSurvivesBudgetIndependentlyOfRanking() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let index = snapshot.semanticIndex
        let ranked = try await index.search("Name", limit: 1, strategy: SBJTestSemanticMatching(paths: [["Name"]]))
        let history = SBJAIInterpretationRequest.HistoricalAddress(turnID: UUID(), path: ["Servings"], address: ["Servings"], availability: .current)
        let request = SBJAIInterpretationRequest(expression: "Name", domain: "Recipe",
            index: index, candidates: ranked.candidates, declarationLimit: 2, feedback: "", preferredPaths: [],
            conversation: .init(), runtimeMemberMatches: [], deprioritizedPaths: [], historicalMemberMatches: [], historicalAddresses: [history], discoveryPaths: [], inspectionPath: nil, exchange: nil)
        #expect(request.declarations.first?.path == ["Servings"])
        #expect(request.declarations.contains { $0.path == ["Servings"] })
        let prompt = try request.prompt(declarations: request.declarations)
        #expect(prompt.contains("\"retrievalRank\":1"))
        #expect(prompt.contains("Historical address availability"))
        #expect(prompt.contains("\"declarationID\":1"))
        let retained = request.declarations.filter { request.isRequired($0) }
        #expect(retained.count == 1)
        #expect(request.preservesRequiredAddresses(retained))
        #expect(throws: SBJAIInterpretationError.contextTooSmall) {
            try request.prompt(declarations: request.declarations.filter { !request.isRequired($0) })
        }
    }

    @Test func multipleConcreteReferencesSurviveRecovery() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let path = ["Pantry By ID", "*", "Quantity"]
        let references = ["stock-001", "stock-002"].map { key in
            SBJAIInterpretationRequest.HistoricalAddress(turnID: UUID(), path: path,
                address: ["Pantry By ID", key, "Quantity"], availability: .current)
        }
        let request = SBJAIInterpretationRequest(expression: "Unrelated expression", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 2, feedback: "Recovery",
            preferredPaths: [["Name"]], conversation: .init(), runtimeMemberMatches: [], deprioritizedPaths: [path],
            historicalMemberMatches: [], historicalAddresses: references, discoveryPaths: [], inspectionPath: nil, exchange: nil)
        #expect(request.declarations.map(\.address) == references.map(\.address))
        #expect(request.preservesRequiredAddresses(request.declarations))
        #expect(!request.preservesRequiredAddresses(Array(request.declarations.prefix(1))))
        let reversed = Array(request.declarations.reversed())
        let prompt = try request.prompt(declarations: reversed)
        #expect(prompt.contains("\"declarationID\":2"))
        #expect(prompt.contains("\"declarationID\":1"))
    }

    @Test func commonWorkflowIsPresentInAllMainInstructionRepresentations() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let native = SBJSessionInstructions(domain: "Recipe", documentName: "Recipe", encoding: SBJJSONSchemaStructuralEncoding())
        let guided = SBJAIInterpretationRequest(expression: "Any request", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 2)
        #expect(native.base.contains(SBJAIWorkflowInstructions.foundation))
        #expect(native.reduced(snapshot: snapshot, rootLimit: 2).contains(SBJAIWorkflowInstructions.foundation))
        #expect(guided.instructions.contains(SBJAIWorkflowInstructions.foundation))
    }

    @Test func instructionContractCoversAvailableOperations() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let guided = SBJAIInterpretationRequest(expression: "Change that to 7", domain: "Recipe",
            index: snapshot.guidedSemanticIndex, candidates: [], declarationLimit: 100)
        let ordinary: [SBJAIReasoningDecision.Action] = [.respond, .requestClarification, .searchStructure,
            .inspectStructure, .discoverMembers, .readValue, .readDescription, .count, .presence, .list, .mutateValue]
        let methods: [SBJAIReasoningDecision.Action] = [.invokeMethod, .previewMethod, .proposeMethod, .proposeCommand]
        for action in ordinary + methods {
            #expect(guided.instructions.contains("- \(action.rawValue):"))
        }
        #expect(guided.instructions.contains("A read has no replacement argument."))
        #expect(guided.instructions.contains("mandatory human confirmation"))
        #expect(guided.instructions.contains("Historical declarationID links"))
        #expect(guided.instructions.contains("ordinary reads terminate operation selection"))
        let native = SBJSessionInstructions(domain: "Recipe", documentName: "Recipe", encoding: SBJJSONSchemaStructuralEncoding())
        for representation in [native.base, native.reduced(snapshot: snapshot, rootLimit: 0)] {
            for operation in SBJAIToolID.allCases {
                #expect(representation.contains(operation.rawValue))
            }
            #expect(representation.contains("after explicit human approval and successful commit"))
            #expect(representation.contains("Only one reviewed change is allowed per turn"))
            #expect(!representation.contains("- proposeCommand:"))
        }
        #expect(SBJAIWorkflowInstructions.member.contains("current request in conversation"))
        #expect(SBJAIWorkflowInstructions.replacement.contains("only current evidence"))
        #expect(SBJAIWorkflowInstructions.synthesis.contains("resolved path"))
    }

    @Test func validatesStructureWithoutReinterpretingAuthorization() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let servings = try #require(snapshot.declaredName(for: [.field("servings")]))
        let request = SBJAIInterpretationRequest(expression: "Change servings", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 100)
        for decision in [
            SBJAIReasoningDecision(action: .readValue, path: ["Invented"], selectors: [], value: "", detail: ""),
            .init(action: .count, path: [servings], selectors: [], value: "", detail: "")
        ] {
            #expect(throws: SBJAIInterpretationError.self) { try request.validate(decision, visible: request.declarations) }
        }
        try request.validate(.init(action: .mutateValue, path: [servings], selectors: [], value: "8", detail: ""), visible: request.declarations)
        let search = SBJAIReasoningDecision(action: .searchStructure, path: [], selectors: [], value: "", detail: "jacket size")
        try request.validate(search, visible: [])
        let read = SBJAIReasoningDecision(action: .readValue, path: [servings], selectors: [], value: "", detail: "")
        #expect(throws: SBJAIInterpretationError.self) { try request.validate(read, visible: []) }
    }

    @Test func pathIndependentResponseRequiresNoDeclaration() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "Hello", domain: "Allow ordinary conversation.",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 0)
        #expect(request.instructions.contains("respond: no document access needed; declarationID 0"))
        let decision = try request.numberedDecision(action: .respond, declarationID: 0,
            members: [], value: "", detail: "Hello!", visible: [])
        #expect(try request.selectionPositions(action: .respond, declarationID: 0, visible: []).isEmpty)
        try request.validate(decision, visible: [])
        #expect(decision.path.isEmpty)
        #expect(decision.detail == "Hello!")
        for invalid in [
            SBJAIReasoningDecision(action: .respond, path: ["Name"], selectors: [], value: "", detail: "Hello!"),
            .init(action: .respond, path: [], selectors: [], value: "", detail: ""),
            .init(action: .respond, path: [], selectors: [], value: "1", detail: "Hello!")
        ] {
            #expect(throws: SBJAIInterpretationError.self) { try request.validate(invalid, visible: []) }
        }
        #expect(throws: SBJAIInterpretationError.self) {
            try request.selectionPositions(action: .readValue, declarationID: 0, visible: [])
        }
    }

    @Test func numberedDeclarationsPreservePathsAndMemberPositions() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "Name of olive oil in pantry", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 1000)
        let root = try #require(request.declarations.firstIndex { $0.path == ["Name"] })
        let member = try #require(request.declarations.firstIndex { $0.path == ["Pantry By ID", "*", "Name"] })
        let read = try request.numberedDecision(action: .readValue, declarationID: root + 1, members: [], value: "", detail: "", visible: request.declarations)
        try request.validate(read, visible: request.declarations)
        #expect(read.path == ["Name"])
        let selected = try request.numberedDecision(action: .readValue, declarationID: member + 1, members: ["Olive oil"], value: "", detail: "", visible: request.declarations)
        try request.validate(selected, visible: request.declarations)
        #expect(selected.selectors == [.init(position: 2, expression: "Olive oil")])
        for (id, members) in [(root + 1, ["Name"]), (member + 1, ["*"]), (member + 1, []), (request.declarations.count + 1, [])] {
            #expect(throws: SBJAIInterpretationError.self) {
                try request.numberedDecision(action: .readValue, declarationID: id, members: members, value: "", detail: "", visible: request.declarations)
            }
        }
    }

    @Test func memberGenerationRequirementsDependOnlyOnSelectedDeclaration() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "Recipe", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 1000)
        let visible = request.declarations
        let leaf = try #require(visible.firstIndex { $0.path == ["Finishing ingredient", "Name"] }) + 1
        let servings = try #require(visible.firstIndex { $0.path == ["Servings"] }) + 1
        let member = try #require(visible.firstIndex { $0.path == ["Pantry By ID", "*", "Quantity"] }) + 1
        let nested = try #require(visible.firstIndex { $0.path == ["Ingredient Batches", "*"] }) + 1
        #expect(try request.selectionPositions(action: .readValue, declarationID: leaf, visible: visible).isEmpty)
        #expect(try request.selectionPositions(action: .mutateValue, declarationID: servings, visible: visible).isEmpty)
        #expect(try request.selectionPositions(action: .readValue, declarationID: member, visible: visible) == [2])
        #expect(try request.selectionPositions(action: .readDescription, declarationID: member, visible: visible).isEmpty)
        #expect(try request.selectionPositions(action: .count, declarationID: nested, visible: visible) == [2])
        #expect(throws: SBJAIInterpretationError.self) {
            try request.selectionPositions(action: .count, declarationID: servings, visible: visible)
        }
    }

    @Test func operationFilteringPreservesIndependentAndNestedDeclarations() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let request = SBJAIInterpretationRequest(expression: "Recipe", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 100)
        let reads = request.compatibleDeclarations(for: .readValue)
        #expect(reads.allSatisfy { $0.kind == "value" })
        #expect(reads.contains { $0.path == ["Vegetarian"] })
        let counts = request.compatibleDeclarations(for: .count)
        #expect(counts.contains { $0.path == ["Ingredient Batches", "*"] })
        #expect(!counts.contains { $0.path == ["Servings"] })
        let presence = request.compatibleDeclarations(for: .presence)
        #expect(presence.contains { $0.path == ["Optional Garnish"] })
        #expect(!presence.contains { $0.path == ["Optional Garnish", "Name"] })
        let edits = request.compatibleDeclarations(for: .mutateValue)
        #expect(edits.allSatisfy { $0.kind == "value" })
        #expect(edits.contains { $0.path == ["Servings"] && $0.scalarType == "Int" })
        try request.validate(.init(action: .mutateValue, path: ["Servings"], selectors: [], value: "7", detail: ""), visible: request.declarations)
    }

    @Test func memberSelectorsAreValidated() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let pantry = try #require(snapshot.declaredName(for: [.field("pantryByID")]))
        let name = try #require(snapshot.declaredName(for: [.field("pantryByID"), .member, .field("value"), .field("name")]))
        let request = SBJAIInterpretationRequest(expression: "Name of olive oil in pantry", domain: "Recipe",
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 1000)
        let path = [pantry, "*", name]
        let valid = SBJAIReasoningDecision(action: .readValue, path: path, selectors: [.init(position: 2, expression: "Olive oil")], value: "", detail: "")
        try request.validate(valid, visible: request.declarations)
        let missing = SBJAIReasoningDecision(action: .readValue, path: path, selectors: [], value: "", detail: "")
        #expect(throws: SBJAIInterpretationError.self) { try request.validate(missing, visible: request.declarations) }
        #expect(valid.selectors.first?.expression == "Olive oil")
    }
}
#endif
