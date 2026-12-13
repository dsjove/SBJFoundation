import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

private struct FixedEmbedding: SBJAIEmbeddingProvider {
    let value: Double?
    func similarities(query: String, documents: [String]) async throws -> [Double?] {
        documents.map { $0.contains("Experience level") ? value : nil }
    }
}

private struct FailingEmbedding: SBJAIEmbeddingProvider {
    struct Failure: Error {}
    func similarities(query: String, documents: [String]) async throws -> [Double?] { throw Failure() }
}

@Suite("Semantic declaration retrieval")
struct SBJAISemanticSearchTests {
    @Test func namesAliasesAndAncestry() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let level = try #require(snapshot.semanticIndex.entries.first { $0.path == ["Experience level"] })
        #expect(level.aliases.contains("Record level"))
        let path = ["Items", "*", "Rank number"]
        let entry = try #require(snapshot.semanticIndex.entries.first { $0.path == path })
        #expect(entry.memberPositions == [2])
        #expect(entry.sourceName == "rank")
        let result = try await snapshot.semanticIndex.search("arbitrary opaque query", limit: 2,
            strategy: SBJTestSemanticMatching(paths: [path, level.path]))
        #expect(result.candidates.map(\.path) == [path, level.path])
        #expect(result.candidates.first?.memberPositions == [2])
    }

    @Test func delegatedEmbeddingsAndNoLinguisticFallback() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let strategy = SBJAIEmbeddingSemanticMatching(embedding: FixedEmbedding(value: 0.9), name: "test")
        let result = try await snapshot.semanticIndex.search("proficiency", limit: 2, strategy: strategy)
        #expect(result.candidates.first?.path == ["Experience level"])
        #expect(result.candidates.first?.embedding == 0.9)
        #expect(result.candidates.first?.lexical == 0)
        let failing = SBJAIEmbeddingSemanticMatching(embedding: FailingEmbedding(), name: "failure")
        await #expect(throws: FailingEmbedding.Failure.self) {
            try await snapshot.semanticIndex.search("record level", limit: 3, strategy: failing)
        }
        let noService = try await snapshot.semanticIndex.search("record level", limit: 3, strategy: SBJAINoSemanticMatching())
        #expect(noService.candidates.isEmpty)
    }

    @Test func serviceReceivesOpaqueExpressionsWithoutHostInterpretation() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let queries = ["What is Pebble’s HP?", "¿Cuántas porciones?", "石のHPは？", "  exact spacing  "]
        for query in queries {
            let response = SBJTestSemanticMatching(paths: [], responses: [query: [["Experience level"]]])
            let result = try await snapshot.semanticIndex.search(query, limit: 1, strategy: response)
            #expect(result.candidates.first?.path == ["Experience level"])
        }
    }

    @Test func portableSearchBudgetAndLifecycle() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let encoding = SBJExpandedKeyPathEncoding()
        for current in [true, false] {
            let trace = SBJAIToolTrace()
            let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJTestSemanticMatching(paths: [["Experience level"]]), isCurrent: { current }, structuralEncoding: encoding, trace: trace, leafMutation: { _, _ in "status: denied" }, collectionMutation: { _ in "status: denied" })
            let tools = try request.portableTools(tokenCount: { _ in nil }, contextCapacity: { nil })
            let find = try #require(tools.first { $0.descriptor.name == "findPaths" })
            let result = try await find.call(arguments: Data(#"{"query":"record level"}"#.utf8))
            if current {
                let decoded = try JSONDecoder().decode(SBJAISemanticIndex.Result.self, from: Data(result.utf8))
                #expect(decoded.candidates.first?.path == ["Experience level"])
                #expect(decoded.candidates.count <= 5)
            } else {
                #expect(result == encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)))
            }
            #expect(trace.count == 1)
            await #expect(throws: SBJAIToolInvocation.ArgumentError.self) {
                try await find.call(arguments: Data(#"{"query":42}"#.utf8))
            }
        }
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJTestSemanticMatching(paths: [["Experience level"]]), isCurrent: { true }, structuralEncoding: encoding, trace: SBJAIToolTrace(), leafMutation: { _, _ in "status: denied" }, collectionMutation: { _ in "status: denied" })
        let executor = request.executor(tokenCount: { _ in 101 }, contextCapacity: { 100 })
        let oversized = try await executor.execute(.findPaths("record level"), diagnosticArguments: "test")
        #expect(oversized == encoding.encodeReadResult(.error(SBJAINativeToolGuidance.resultTooLarge)))
    }

    #if DEBUG
    @Test func canonicalSamplePathsAreResolvable() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let entries = snapshot.semanticIndex.entries
        #expect(entries.contains { $0.path == ["Finishing ingredient"] && $0.aliases.contains { $0.caseInsensitiveCompare("topping") == .orderedSame } })
        #expect(entries.contains { $0.path == ["Servings"] })
        #expect(entries.contains { $0.path == ["Optional Servings"] })
        #expect(entries.contains { $0.path == ["Name"] })
        #expect(entries.contains { $0.path == ["Ingredients", "*", "Name"] && $0.memberPositions == [2] })
        let pantry = try #require(snapshot.declaredName(for: [.field("pantryByID")]))
        let name = try #require(snapshot.declaredName(for: [.field("pantryByID"), .member, .field("value"), .field("name")]))
        let entry = try #require(snapshot.semanticIndex.entries.first { $0.path == [pantry, "*", name] })
        #expect(entry.memberPositions == [2])
        let value = try snapshot.modelQuery(.read, stringKeyPath: [pantry, "stock-002", name])
        guard case .value(let read) = value else { Issue.record("Expected value"); return }
        #expect(read.value == .text("Olive oil"))
        let batch = try #require(snapshot.declaredName(for: [.field("ingredientBatches")]))
        #expect(snapshot.semanticIndex.entries.contains { $0.path == [batch, "*", "*", "Name"] && $0.memberPositions == [2, 3] })
        let choices = try #require(snapshot.declaredName(for: [.field("garnishChoices")]))
        #expect(snapshot.semanticIndex.entries.contains { $0.path == [choices, "*", "Name"] && $0.memberPositions == [2] })
        #expect(!snapshot.semanticIndex.entries.contains { $0.searchText.contains("stock-002") || $0.searchText.contains("Parsley") })
    }
    #endif
}

#if canImport(NaturalLanguage) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
@Suite("Apple sentence embeddings")
struct SBJAIAppleEmbeddingTests {
    @Test func identicalSentencesAndConcurrentRequests() async throws {
        let provider = SBJAIAppleSentenceEmbedding.shared
        async let first = provider.similarities(query: "size of a coat", documents: ["size of a coat", "jacket color"])
        async let second = provider.similarities(query: "size of a coat", documents: ["size of a coat"])
        let (a, b) = try await (first, second)
        #expect(a.count == 2)
        #expect(b.count == 1)
        // System embedding assets are not guaranteed to be installed.
        if let exact = a[0] {
            #expect(exact > 0.99)
            #expect(b[0] == exact)
            if let other = a[1] { #expect(other.isFinite && (0...1).contains(other)) }
        }
    }
}
#endif
