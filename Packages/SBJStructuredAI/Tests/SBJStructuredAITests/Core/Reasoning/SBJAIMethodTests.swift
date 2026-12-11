#if DEBUG
import Foundation
import Testing
import SBJStructure
import SBJLocalization
@testable import SBJStructuredAI

@SBJStructure
private struct MethodEffectFixture {
    var count = 1
    static let externalOperationNomenclature = SBJNomenclature(title: "External operation")
    static let unclassifiedOperationNomenclature = SBJNomenclature(title: "Unclassified operation")
    static let invalidCalculationNomenclature = SBJNomenclature(title: "Invalid calculation")

    static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
        switch method.sourceName {
        case "externalOperation": .externalCommand
        case "invalidCalculation": .calculation
        default: .unspecified
        }
    }

    func externalOperation() -> Int { Issue.record("External operation invoked"); return count }
    func unclassifiedOperation() -> Int { Issue.record("Unclassified operation invoked"); return count }
    mutating func invalidCalculation() -> Int { count += 1; return count }
}

@MainActor
struct SBJAIMethodTests {
    private let encoding = SBJJSONSchemaStructuralEncoding()

    private func path(_ name: String, owner: [SBJStructuralSemanticStep], snapshot: SBJSemanticReadSnapshot) throws -> [String] {
        try #require(snapshot.guidedSemanticIndex.entries.first { entry in
            guard let method = snapshot.guidedSemanticIndex.method(for: entry.path) else { return false }
            return method.ownerPath == owner && method.definition.sourceName == name
        }).path
    }

    private func decision(_ action: SBJAIReasoningDecision.Action, path: [String], value: String,
                          selectors: [SBJAIReasoningDecision.Selector]) -> SBJAIReasoningDecision {
        .init(action: action, path: path, selectors: selectors, value: value, detail: "")
    }

    @Test func methodsAreSearchableWithoutBecomingProperties() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let methodPath = try path("scaleRecipe", owner: [], snapshot: snapshot)
        #expect(snapshot.semanticIndex.methodCount == 0)
        #expect(!snapshot.semanticIndex.entries.contains { $0.path == methodPath })
        #expect(!encoding.encodeKeyPaths(snapshot).contains("scaleRecipe"))
        let ranked = try await snapshot.guidedSemanticIndex.search("resize recipe", limit: 8, strategy: SBJAILexicalSemanticMatching())
        #expect(ranked.candidates.contains { $0.path == methodPath && $0.kind == "method" })
        let request = SBJAIInterpretationRequest(expression: "Resize recipe", domain: "Recipe", allowsMutation: true,
            index: snapshot.guidedSemanticIndex, candidates: ranked.candidates, declarationLimit: 100)
        let method = try #require(request.declarations.first { $0.path == methodPath }?.method)
        #expect(method.parameters.first?.name == "count")
        #expect(method.parameters.first?.title == "Target servings")
        #expect(method.intents.contains(.propose))
        let proposal = decision(.proposeMethod, path: methodPath, value: "[8]", selectors: [])
        try request.validate(proposal, visible: request.declarations)
        try request.validate(decision(.readDescription, path: methodPath, value: "", selectors: []), visible: request.declarations)
        let metadata = try #require(snapshot.guidedSemanticIndex.description(for: methodPath))
        #expect(metadata["nomenclature"]?["children"]?["count"]?["title"] == .text("Target servings"))
    }

    @Test func calculationReturnsDomainResultAndRejectsInvalidArguments() throws {
        let root = SBJStructureSampleModel()
        let snapshot = try SBJSemanticReadSnapshot(instance: root)
        let methodPath = try path("projectedPreparationMinutes", owner: [], snapshot: snapshot)
        let result = try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
            decision: decision(.invokeMethod, path: methodPath, value: "[3,false]", selectors: []),
            resolvedPath: methodPath, intent: .calculate, allowsMutation: false,
            authorization: { _, intent in intent == .calculate }, encoding: encoding, isolation: .valueSemantic) { _, _ in
                Issue.record("A calculation must not stage a change")
            }
        #expect(result.evidence == "method result: 60")
        #expect(!result.proposed)
        #expect(root.servings == 4)
        let missing = try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
            decision: decision(.invokeMethod, path: methodPath, value: "[0,true]", selectors: []),
            resolvedPath: methodPath, intent: .calculate, allowsMutation: false,
            authorization: { _, intent in intent == .calculate }, encoding: encoding, isolation: .valueSemantic) { _, _ in
                Issue.record("A calculation must not stage a change")
            }
        #expect(missing.evidence == "method result: null")
        #expect(throws: SBJMethodInvocationError.invalidArgument(index: 0)) {
            try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
                decision: decision(.invokeMethod, path: methodPath, value: "[\"3\",false]", selectors: []),
                resolvedPath: methodPath, intent: .calculate, allowsMutation: false,
                authorization: { _, _ in true }, encoding: encoding, isolation: .valueSemantic) { _, _ in Issue.record("Unexpected stage") }
        }
        #expect(throws: SBJAIMethodExecution.Failure.unauthorized) {
            try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
                decision: decision(.invokeMethod, path: methodPath, value: "[3,false]", selectors: []),
                resolvedPath: methodPath, intent: .calculate, allowsMutation: false,
                authorization: { _, _ in false }, encoding: encoding, isolation: .valueSemantic) { _, _ in Issue.record("Unexpected stage") }
        }
    }

    @Test func previewAndProposalResolveExactNestedReceiver() throws {
        let root = SBJStructureSampleModel()
        let snapshot = try SBJSemanticReadSnapshot(instance: root)
        let methodPath = try path("scaleQuantity", owner: [.property("pantryByID"), .member, .dictionaryValue], snapshot: snapshot)
        #expect(methodPath.dropLast() == ["Pantry By ID", "*"])
        let resolved = ["Pantry By ID", "stock-002", methodPath.last!]
        let selector = SBJAIReasoningDecision.Selector(position: 2, expression: "stock-002")
        let preview = try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
            decision: decision(.previewMethod, path: methodPath, value: "[3]", selectors: [selector]),
            resolvedPath: resolved, intent: .preview, allowsMutation: false,
            authorization: { _, intent in intent == .preview }, encoding: encoding, isolation: .valueSemantic) { _, _ in
                Issue.record("Preview must not stage a change")
            }
        #expect(preview.evidence.contains("Projected changes (not applied)"))
        #expect(preview.evidence.contains("2 → 6"))
        #expect(root.pantryByID["stock-002"]?.quantity == 2)
        var staged: SBJStructureSampleModel?
        let proposal = try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
            decision: decision(.proposeMethod, path: methodPath, value: "[3]", selectors: [selector]),
            resolvedPath: resolved, intent: .propose, allowsMutation: true,
            authorization: { _, intent in intent == .propose }, encoding: encoding, isolation: .valueSemantic) { candidate, changes in
                #expect(!changes.isEmpty)
                staged = candidate
            }
        #expect(proposal.proposed)
        #expect(staged?.pantryByID["stock-001"]?.quantity == 1)
        #expect(staged?.pantryByID["stock-002"]?.quantity == 6)
        #expect(root.pantryByID["stock-002"]?.quantity == 2)
        #expect(throws: SBJAIMethodExecution.Failure.incompatible) {
            try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
                decision: decision(.proposeMethod, path: methodPath, value: "[3]", selectors: [selector]),
                resolvedPath: resolved, intent: .propose, allowsMutation: false,
                authorization: { _, _ in true }, encoding: encoding, isolation: .valueSemantic) { _, _ in Issue.record("Unexpected stage") }
        }
    }

    @Test func externalAndUnclassifiedEffectsAreDeniedBeforeAuthorization() throws {
        let root = MethodEffectFixture()
        let snapshot = try SBJSemanticReadSnapshot(instance: root)
        for name in ["externalOperation", "unclassifiedOperation"] {
            let methodPath = try path(name, owner: [], snapshot: snapshot)
            let method = try #require(snapshot.guidedSemanticIndex.method(for: methodPath))
            for intent in SBJAIMethodIntent.allCases {
                let compatible = intent == .command && name == "externalOperation"
                #expect(SBJAIMethodSemantics.compatible(method, intent: intent, allowsMutation: true) == compatible)
            }
            #expect(throws: SBJAIMethodExecution.Failure.incompatible) {
                try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
                    decision: decision(.proposeCommand, path: methodPath, value: "[]", selectors: []),
                    resolvedPath: methodPath, intent: .command, allowsMutation: true,
                    authorization: { _, _ in Issue.record("Command entered the local method executor"); return true },
                    encoding: encoding, isolation: .valueSemantic) { _, _ in Issue.record("Unexpected stage") }
            }
            #expect(throws: SBJAIMethodExecution.Failure.incompatible) {
                try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
                    decision: decision(.invokeMethod, path: methodPath, value: "[]", selectors: []),
                    resolvedPath: methodPath, intent: .calculate, allowsMutation: true,
                    authorization: { _, _ in Issue.record("Incompatible effect reached authorization"); return true },
                    encoding: encoding, isolation: .valueSemantic) { _, _ in Issue.record("Unexpected stage") }
            }
        }
    }

    @Test func declaredCalculationCannotChangeReceiver() throws {
        let root = MethodEffectFixture()
        let snapshot = try SBJSemanticReadSnapshot(instance: root)
        let methodPath = try path("invalidCalculation", owner: [], snapshot: snapshot)
        #expect(throws: SBJStructuralExecutionError.calculationChangedReceiver) {
            try SBJAIMethodExecution.invoke(root: root, snapshot: snapshot,
                decision: decision(.invokeMethod, path: methodPath, value: "[]", selectors: []),
                resolvedPath: methodPath, intent: .calculate, allowsMutation: false,
                authorization: { _, _ in true }, encoding: encoding, isolation: .valueSemantic) { _, _ in Issue.record("Unexpected stage") }
        }
        #expect(root.count == 1)
    }

}
#endif
