#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

struct SBJAIInterpretationTests {
    @Test func independentStructureIsNotRestrictedToRanking() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let vegetarian = try #require(snapshot.declaredName(for: [.field("vegetarian")]))
        let request = SBJAIInterpretationRequest(expression: "Is this dish meat-free?", domain: "Recipe", allowsMutation: false,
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

    @Test func validatesStructureWithoutReinterpretingAuthorization() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let servings = try #require(snapshot.declaredName(for: [.field("servings")]))
        let request = SBJAIInterpretationRequest(expression: "Change servings", domain: "Recipe", allowsMutation: false,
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
        let request = SBJAIInterpretationRequest(expression: "Hello", domain: "Allow ordinary conversation.", allowsMutation: false,
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 0)
        #expect(request.instructions.contains("choose respond with declarationID 0"))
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
        let request = SBJAIInterpretationRequest(expression: "Name of olive oil in pantry", domain: "Recipe", allowsMutation: false,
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
        let request = SBJAIInterpretationRequest(expression: "Recipe", domain: "Recipe", allowsMutation: true,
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
        let request = SBJAIInterpretationRequest(expression: "Recipe", domain: "Recipe", allowsMutation: true,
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
        let readOnly = SBJAIInterpretationRequest(expression: "Recipe", domain: "Recipe", allowsMutation: false,
            index: snapshot.semanticIndex, candidates: [], declarationLimit: 100)
        #expect(readOnly.compatibleDeclarations(for: .mutateValue) == edits)
        #expect(readOnly.instructions == request.instructions)
        try readOnly.validate(.init(action: .mutateValue, path: ["Servings"], selectors: [], value: "7", detail: ""), visible: readOnly.declarations)
    }

    @Test func memberSelectorsAreValidated() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let pantry = try #require(snapshot.declaredName(for: [.field("pantryByID")]))
        let name = try #require(snapshot.declaredName(for: [.field("pantryByID"), .member, .field("value"), .field("name")]))
        let request = SBJAIInterpretationRequest(expression: "Name of olive oil in pantry", domain: "Recipe", allowsMutation: false,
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
