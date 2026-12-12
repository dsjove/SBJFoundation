import Foundation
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

    @Test func browseBranchesWithoutLiveMembers() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let empty = try #require(snapshot.declaredName(for: [.field("empty")]))
        let title = try #require(snapshot.declaredName(for: [.field("empty"), .member, .field("neverInstantiatedField")]))
        let executor = SBJAIDiscoveryExecutor(context: .init(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { true }, structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(), tokenCount: { _ in nil }, contextCapacity: { nil }))
        let branch = try await executor.structure(path: [empty], offset: 0)
        let page = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Declaration>.self, from: Data(branch.utf8))
        #expect(page.items.contains { $0.path == [empty, "*"] && $0.memberPositions == [2] })
        let member = try await executor.structure(path: [empty, "*"], offset: 0)
        let memberPage = try JSONDecoder().decode(SBJAIDiscoveryExecutor.Page<SBJAIDiscoveryExecutor.Declaration>.self, from: Data(member.utf8))
        #expect(memberPage.items.contains { $0.path == [empty, "*", title] })
        let foldedBranch = try await executor.structure(path: [empty.lowercased()], offset: 0)
        #expect(foldedBranch == branch)
        let missing = try await executor.structure(path: ["not a declared field"], offset: 0)
        #expect(missing.contains("Unknown declaration"))
    }

    @Test func memberSearchRetainsAmbiguityAndExactKeys() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let items = try #require(snapshot.declaredName(for: [.field("items")]))
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { true }, structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(), leafMutation: { _, _ in "status: denied" }, collectionMutation: { _ in "status: denied" })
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
            .init(context: .init(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { current }, structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(), tokenCount: { _ in budget }, contextCapacity: { budget == nil ? nil : 100 }))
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
