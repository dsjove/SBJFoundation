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
        let lexical = SBJAILexicalSemanticMatching()
        let alias = try await snapshot.semanticIndex.search("record level", limit: 5, strategy: lexical)
        #expect(alias.candidates.first?.path == ["Experience level"])
        #expect(alias.candidates.first?.score == 1)
        let rank = try await snapshot.semanticIndex.search("items rank", limit: 5, strategy: lexical)
        let candidate = try #require(rank.candidates.first)
        #expect(candidate.path == ["Items", "*", "Rank number"])
        #expect(candidate.memberPositions == [2])
        let unknown = try await snapshot.semanticIndex.search("zzzxxyyy", limit: 5, strategy: lexical)
        #expect(unknown.candidates.isEmpty)
    }

    @Test func unqualifiedAliasOutranksQualifiedAliasAndMember() async throws {
        // Focused ranking fixture: equal aliases on direct and member fields,
        // plus an otherwise similar qualified concept. No domain-specific rules.
        let direct = SBJAISemanticIndex.Entry(path: ["Inventory", "Quantity"], memberPositions: [],
            primaryName: "Quantity", aliases: ["qty"], sourceName: "quantity", ancestorNames: ["Inventory"],
            descriptions: ["Current quantity"], kind: "value", declaration: nil)
        let maximum = SBJAISemanticIndex.Entry(path: ["Inventory", "Maximum Quantity"], memberPositions: [],
            primaryName: "Maximum Quantity", aliases: ["max qty"], sourceName: "maximumQuantity", ancestorNames: ["Inventory"],
            descriptions: ["Maximum quantity"], kind: "value", declaration: nil)
        let member = SBJAISemanticIndex.Entry(path: ["Items", "*", "Quantity"], memberPositions: [2],
            primaryName: "Quantity", aliases: ["qty"], sourceName: "quantity", ancestorNames: ["Items"],
            descriptions: ["Current quantity"], kind: "value", declaration: nil)
        let matching = SBJAILexicalSemanticMatching()
        let scores = try await matching.scores(query: "What is my qty?", entries: [maximum, direct, member])
        #expect(scores[1].total == 1)
        #expect(scores[1].total > scores[2].total)
        #expect(scores[2].total > scores[0].total)
        let qualified = try await matching.scores(query: "What is my max qty?", entries: [maximum, direct, member])
        #expect(qualified[0].total == 1)
        #expect(qualified[0].total > qualified[1].total)
        let memberQuery = try await matching.scores(query: "items qty", entries: [maximum, direct, member])
        #expect(memberQuery[2].total > memberQuery[1].total)
    }

    @Test func qualifiedSourceNameOutranksParent() async throws {
        let parent = SBJAISemanticIndex.Entry(path: ["Items"], memberPositions: [],
            primaryName: "Items", aliases: [], sourceName: "items", ancestorNames: [],
            descriptions: [], kind: "array", declaration: nil)
        let field = SBJAISemanticIndex.Entry(path: ["Items", "*", "Rank number"], memberPositions: [2],
            primaryName: "Rank number", aliases: ["Training tier"], sourceName: "rank", ancestorNames: ["Items"],
            descriptions: ["Relative training rank."], kind: "value", declaration: nil)
        let unrelated = SBJAISemanticIndex.Entry(path: ["Other", "*", "Rank number"], memberPositions: [2],
            primaryName: "Rank number", aliases: ["Training tier"], sourceName: "rank", ancestorNames: ["Other"],
            descriptions: ["Items rank."], kind: "value", declaration: nil)
        let matching = SBJAILexicalSemanticMatching()
        let entries = [parent, field, unrelated]
        let qualified = try await matching.scores(query: "items rank", entries: entries)
        #expect(qualified[1].total > qualified[0].total)
        #expect(qualified[1].total > qualified[2].total)
        let unqualified = try await matching.scores(query: "items", entries: entries)
        #expect(unqualified[0].total == 1)
        #expect(unqualified[0].total > unqualified[1].total)
    }

    @Test func directAliasInNamedRequestOutranksIncidentalDescription() async throws {
        let field = SBJAISemanticIndex.Entry(path: ["Items", "*", "Quantity"], memberPositions: [2],
            primaryName: "Quantity", aliases: ["qty"], sourceName: "quantity", ancestorNames: ["Items"],
            descriptions: [], kind: "value", declaration: nil)
        let unrelated = SBJAISemanticIndex.Entry(path: ["Restock"], memberPositions: [],
            primaryName: "Restock", aliases: ["increase qty"], sourceName: "restock", ancestorNames: [],
            descriptions: ["Restock the qty of stock-002."], kind: "value", declaration: nil)
        let scores = try await SBJAILexicalSemanticMatching().scores(query: "What is stock-002’s qty?", entries: [unrelated, field])
        #expect(scores[1].total > scores[0].total)
    }

    @Test func hybridUsesEmbeddingsAndFallsBack() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let strategy = SBJAIHybridSemanticMatching(embedding: FixedEmbedding(value: 0.9), name: "test")
        let result = try await snapshot.semanticIndex.search("proficiency", limit: 2, strategy: strategy)
        #expect(result.candidates.first?.path == ["Experience level"])
        #expect(result.candidates.first?.embedding == 0.9)
        let fallback = SBJAIHybridSemanticMatching(embedding: FailingEmbedding(), name: "fallback")
        let lexical = try await snapshot.semanticIndex.search("record level", limit: 3, strategy: SBJAILexicalSemanticMatching())
        let failed = try await snapshot.semanticIndex.search("record level", limit: 3, strategy: fallback)
        #expect(lexical.candidates == failed.candidates)
    }

    @Test func portableSearchBudgetAndLifecycle() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let encoding = SBJExpandedKeyPathEncoding()
        for current in [true, false] {
            let trace = SBJAIToolTrace()
            let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { current }, structuralEncoding: encoding, trace: trace, leafMutation: nil, collectionMutation: nil)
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
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { true }, structuralEncoding: encoding, trace: SBJAIToolTrace(), leafMutation: nil, collectionMutation: nil)
        let executor = request.executor(tokenCount: { _ in 101 }, contextCapacity: { 100 })
        let oversized = try await executor.execute(.findPaths("record level"), diagnosticArguments: "test")
        #expect(oversized == encoding.encodeReadResult(.error(SBJAINativeToolGuidance.resultTooLarge)))
    }

    #if DEBUG
    @Test func canonicalSamplePathsAreResolvable() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        let lexical = SBJAILexicalSemanticMatching()
        let alias = try await snapshot.semanticIndex.search("topping", limit: 5, strategy: lexical)
        #expect(alias.candidates.first?.path == ["Finishing ingredient"])
        let servings = try await snapshot.semanticIndex.search("What are my servings?", limit: 8, strategy: lexical)
        #expect(servings.candidates.first?.path == ["Servings"])
        let exact = try #require(servings.candidates.first { $0.path == ["Servings"] })
        let qualified = try #require(servings.candidates.first { $0.path == ["Optional Servings"] })
        #expect(exact.score > qualified.score)
        let nameQuery = try await snapshot.semanticIndex.search("What is my name?", limit: snapshot.semanticIndex.entries.count, strategy: lexical)
        #expect(nameQuery.candidates.first?.path == ["Name"])
        let nestedName = try #require(nameQuery.candidates.first { $0.path == ["Ingredients", "*", "Name"] })
        #expect(nestedName.score < 1)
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
