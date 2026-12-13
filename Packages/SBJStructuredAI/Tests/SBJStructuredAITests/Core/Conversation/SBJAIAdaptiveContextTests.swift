import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Adaptive context and paged discovery")
struct SBJAIAdaptiveContextTests {
    @Test func reservePolicy() {
        #expect(SBJAIAdaptiveContext.reserve(capacity: 4096) == 1638)
        #expect(SBJAIAdaptiveContext.fits(instructions: 1400, tools: 1000, capacity: 4096))
        #expect(!SBJAIAdaptiveContext.fits(instructions: 2200, tools: 1000, capacity: 4096))
        #expect(!SBJAIAdaptiveContext.fits(instructions: 0, tools: 0, capacity: 0))
    }

    @Test func guidedBudgetReservesRequestedGeneration() {
        let interpretation = SBJAppleGuidedBudget(capacity: 4096, responseLimit: 384, structured: true)
        #expect(interpretation.inputLimit == 2048)
        #expect(interpretation.fits(instructions: 925, prompt: 1123))
        #expect(!interpretation.fits(instructions: 925, prompt: 1124))
        let synthesis = SBJAppleGuidedBudget(capacity: 4096, responseLimit: 384, structured: false)
        #expect(synthesis.inputLimit == 3072)
        let small = SBJAppleGuidedBudget(capacity: 500, responseLimit: 384, structured: true)
        #expect(small.inputLimit == 116)
        #expect(!small.fits(instructions: 100, prompt: 17))
        #expect(!SBJAppleGuidedBudget(capacity: 384, responseLimit: 384, structured: true).fits(instructions: 0, prompt: 0))
        #expect(!interpretation.fits(instructions: -1, prompt: 0))
    }

    @Test func schemaCanBeDeliveredWithoutOptionalLiveDocument() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let encodings: [any SBJStructuralEncoding] = [
            SBJYAMLStructuralEncoding(useAnchors: true, includeDocumentInInstructions: true),
            SBJYAMLStructuralEncoding(useAnchors: false, includeDocumentInInstructions: true),
            SBJJSONSchemaStructuralEncoding(includeDocumentInInstructions: true),
            SBJExpandedKeyPathEncoding(includeDocumentInInstructions: true)
        ]
        for encoding in encodings {
            let composition = SBJSessionInstructions(domain: "Domain retained.", documentName: "recipe", encoding: encoding)
            let schema = composition.schemaOnly(snapshot: snapshot)
            #expect(schema.contains("Domain retained."))
            #expect(schema.contains(encoding.encodeKeyPaths(snapshot)))
            #expect(!schema.contains("document snapshot ───"))
            #expect(composition.complete(snapshot: snapshot).hasPrefix(schema + "\n\n"))
        }
    }

    @Test func reducedOutlinePrioritizesNavigableBranches() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let root = try #require(snapshot.semanticIndex.children(of: []).first { !snapshot.semanticIndex.children(of: $0.path).isEmpty })
        let outline = SBJAIAdaptiveContext.outline(snapshot, limit: 1)
        #expect(outline.contains(root.path[0]))
        #expect(outline.contains("immediate declarations"))
        #expect(SBJAIAdaptiveContext.outline(snapshot, limit: 0).contains("0 of"))
    }

    @Test func browseBranchesWithoutLiveMembers() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let empty = try #require(snapshot.declaredName(for: [.field("empty")]))
        let title = try #require(snapshot.declaredName(for: [.field("empty"), .member, .field("neverInstantiatedField")]))
        let executor = SBJAIDiscoveryExecutor(context: .init(snapshot: snapshot, semanticMatching: SBJAINoSemanticMatching(), isCurrent: { true }, structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(), tokenCount: { _ in nil }, contextCapacity: { nil }))
        let branch = try await executor.structure(path: [empty], offset: 0)
        let page = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Declaration>.self, from: Data(branch.utf8))
        #expect(page.items.contains { $0.path == [empty, "*"] && $0.memberPositions == [2] })
        #expect(page.path == [empty])
        #expect(page.parent?.path == [empty])
        #expect(page.parent?.childCount == page.total)
        #expect(page.parent?.metadataPartial == true)
        let member = try await executor.structure(path: [empty, "*"], offset: 0)
        let memberPage = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Declaration>.self, from: Data(member.utf8))
        #expect(memberPage.items.contains { $0.path == [empty, "*", title] })
        #expect(memberPage.parent?.path == [empty, "*"])
        #expect(memberPage.parent?.childCount == memberPage.total)
        #expect(memberPage.items.first { $0.path == [empty, "*", title] }?.typeName != nil)
        let foldedBranch = try await executor.structure(path: [empty.lowercased()], offset: 0)
        #expect(foldedBranch == branch)
        let missing = try await executor.structure(path: ["not a declared field"], offset: 0)
        #expect(missing.contains("Unknown declaration"))
    }

    @Test func compactNativeInspectionRetainsRequestedDeclaration() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let path = ["Servings"]
        // A scripted capacity measurement makes the descriptive record too
        // large while allowing its compact structural representation.
        let executor = SBJAIDiscoveryExecutor(context: .init(snapshot: snapshot,
            semanticMatching: SBJAINoSemanticMatching(), isCurrent: { true },
            structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(),
            tokenCount: { $0.contains("The number of portions") ? 11 : 1 }, contextCapacity: { 100 }))
        let result = try await executor.structure(path: path, offset: 0)
        let page = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Declaration>.self, from: Data(result.utf8))
        #expect(page.path == path)
        #expect(page.parent?.path == path)
        #expect(page.parent?.typeName != nil)
        #expect(page.parent?.descriptions.isEmpty == true)
        #expect(page.parent?.metadataPartial == true)
        #expect(page.total == 0)
        #expect(page.nextOffset == nil)
    }

    @Test func memberSearchRetainsAmbiguityAndExactKeys() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let items = try #require(snapshot.declaredName(for: [.field("items")]))
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAINoSemanticMatching(), isCurrent: { true }, structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(), leafMutation: { _, _ in "status: denied" }, collectionMutation: { _ in "status: denied" })
        let tools = try request.portableTools(tokenCount: { _ in nil }, contextCapacity: { nil })
        let tool = try #require(tools.first { $0.descriptor.name == "findMembers" })
        let arguments = try JSONSerialization.data(withJSONObject: ["keyPath": [items], "query": "same", "offset": 0])
        let result = try await tool.call(arguments: arguments)
        let page = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Member>.self, from: Data(result.utf8))
        #expect(page.total == 2)
        #expect(page.items.map(\.key) == ["@1", "@2"])
        #expect(page.items.allSatisfy { $0.title == "Same" })
        #expect(page.nextOffset == nil)
    }

    @Test func pageLargeCollectionAndRespectBudgets() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: (0..<45).map(String.init))
        func executor(current: Bool, budget: Int?) -> SBJAIDiscoveryExecutor {
            .init(context: .init(snapshot: snapshot, semanticMatching: SBJAINoSemanticMatching(), isCurrent: { current }, structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(), tokenCount: { _ in budget }, contextCapacity: { budget == nil ? nil : 100 }))
        }
        let first = try await executor(current: true, budget: nil).members(path: [], query: "", offset: 0)
        let page = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Member>.self, from: Data(first.utf8))
        #expect(page.total == 45)
        #expect(page.items.count == 20)
        #expect(page.nextOffset == 20)
        let second = try await executor(current: true, budget: nil).members(path: [], query: "", offset: 20)
        let secondPage = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Member>.self, from: Data(second.utf8))
        #expect(secondPage.nextOffset == 40)
        #expect(Set(page.items.map(\.key)).isDisjoint(with: secondPage.items.map(\.key)))
        let stale = try await executor(current: false, budget: nil).members(path: [], query: "", offset: 0)
        #expect(stale.contains(SBJAINativeToolGuidance.staleToolResult))
        let oversized = try await executor(current: true, budget: 11).members(path: [], query: "", offset: 0)
        #expect(oversized.contains(SBJAINativeToolGuidance.resultTooLarge))
    }
}
