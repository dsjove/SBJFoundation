#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Native key-path read tools")
struct SBJAIReadToolTests {
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test @MainActor func registersAllReadTools() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let tools = [SBJAIReadValueTool(context: testToolContext(snapshot)), SBJAIReadKeysTool(context: testToolContext(snapshot)), SBJAIReadDescriptionTool(context: testToolContext(snapshot)), SBJAIReadCollectionStateTool(context: testToolContext(snapshot)), SBJAIFindPathsTool(context: testToolContext(snapshot)), SBJAIDiscoverStructureTool(context: testToolContext(snapshot)), SBJAIFindMembersTool(context: testToolContext(snapshot))] as [any Tool]
        let expected = ["readValue", "readKeys", "readDescription", "readCollectionState", "findPaths", "discoverStructure", "findMembers"]
        #expect(tools.map(\.name) == expected)
        #expect(tools.allSatisfy { $0.includesSchemaInInstructions })
        guard SystemLanguageModel.default.isAvailable else { return }
        let session = LanguageModelSession(tools: tools, instructions: "Test document.")
        #expect(Set(SBJAppleAIHistory.nativeToolNames(in: session.transcript)) == Set(expected))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func nativeToolReadsExactPath() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let level = try #require(snapshot.declaredName(for: [.field("level")]))
        let tool = SBJAIReadValueTool(context: testToolContext(snapshot))
        #expect(tool.name == "readValue")
        #expect(tool.description.contains("Read a current value"))
        #expect(SBJAIReadKeysTool(context: testToolContext(snapshot)).name == "readKeys")
        #expect(SBJAIReadKeysTool(context: testToolContext(snapshot)).description.contains("List collection member keys"))
        #expect(SBJAIReadDescriptionTool(context: testToolContext(snapshot)).description.contains("Read field metadata"))
        let result = try await tool.call(arguments: .init(keyPath: [String(level)]))
        #expect(result == "value: 9")
        let metadata = try await SBJAIReadDescriptionTool(context: testToolContext(snapshot)).call(arguments: .init(keyPath: [String(level)]))
        #expect(metadata.contains(#""title": "Experience level""#))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func invalidCollectionPath() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let items = try #require(snapshot.declaredName(for: [.field("items")]))
        let tool = SBJAIReadValueTool(context: testToolContext(snapshot))
        let invalid = try await tool.call(arguments: .init(keyPath: [String(items), "@0"]))
        #expect(invalid == "memberRequired: {action: replace, position: 2}\nkeys: [{\"key\": \"@1\", \"title\": \"Same\"},{\"key\": \"@2\", \"title\": \"Same\"}]")
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func nativeKeyDiscoveryAndNegotiation() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let items = String(try #require(snapshot.declaredName(for: [.field("items")])))
        let rank = String(try #require(snapshot.declaredName(for: [.field("items"), .member, .field("rank")])))
        let result = try await SBJAIReadKeysTool(context: testToolContext(snapshot)).call(arguments: .init(keyPath: [items]))
        #expect(result == "keys: [{\"key\": \"@1\", \"title\": \"Same\"},{\"key\": \"@2\", \"title\": \"Same\"}]")
        let tool = SBJAIReadValueTool(context: testToolContext(snapshot))
        let incomplete = try await tool.call(arguments: .init(keyPath: [items, rank]))
        #expect(incomplete == "memberRequired: {action: insert, position: 2}\nkeys: [{\"key\": \"@1\", \"title\": \"Same\"},{\"key\": \"@2\", \"title\": \"Same\"}]")
        let resolved = try await tool.call(arguments: .init(keyPath: [items, "@2", rank]))
        #expect(resolved == "value: 8")
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func collectionStateTool() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let result = try await SBJAIReadCollectionStateTool(context: testToolContext(snapshot)).call(arguments: .init(keyPath: ["items"]))
        #expect(result == "count: 2")
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func nativeMixedKeyPaths() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let items = try #require(snapshot.declaredName(for: [.field("items")]))
        let rank = try #require(snapshot.declaredName(for: [.field("items"), .member, .field("rank")]))
        let tool = SBJAIReadValueTool(context: testToolContext(snapshot))
        let second = try await tool.call(arguments: .init(keyPath: [String(items), "@2", String(rank)]))
        #expect(second == "value: 8")
        let tags = try #require(snapshot.declaredName(for: [.field("tags")]))
        let named = try await tool.call(arguments: .init(keyPath: [String(tags), "North"]))
        #expect(named == #"value: "North""#)
        let description = try await SBJAIReadDescriptionTool(context: testToolContext(snapshot)).call(arguments: .init(keyPath: [String(items), "@1", String(rank)]))
        #expect(description.contains(#""type": "Int""#))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func metadataForAbsentField() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let parent = try #require(snapshot.declaredName(for: [.field("absent")]))
        let field = try #require(snapshot.declaredName(for: [.field("absent"), .field("neverInstantiatedField")]))
        let result = try await SBJAIReadDescriptionTool(context: testToolContext(snapshot)).call(arguments: .init(keyPath: [String(parent), String(field)]))
        #expect(result.contains("Describes the type even when its instance is absent."))
    }


    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func selectedEncodingRendersReadAndMutationFailures() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let encoding = ResultProbeEncoding()
        let expected = encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult))
        let current: @MainActor @Sendable () -> Bool = { false }
        let toolContext = SBJAIToolContext(snapshot: snapshot, isCurrent: current, model: SystemLanguageModel.default, structuralEncoding: encoding, trace: SBJAIToolTrace())
        let value = SBJAIReadValueTool(context: toolContext)
        let keys = SBJAIReadKeysTool(context: toolContext)
        let description = SBJAIReadDescriptionTool(context: toolContext)
        let count = SBJAIReadCollectionStateTool(context: toolContext)
        #expect(try await value.call(arguments: .init(keyPath: [])) == expected)
        #expect(try await keys.call(arguments: .init(keyPath: [])) == expected)
        #expect(try await description.call(arguments: .init(keyPath: [])) == expected)
        #expect(try await count.call(arguments: .init(keyPath: [])) == expected)

        let trace = toolContext.trace.diagnostics(from: 0, attempt: 1).joined(separator: "\n")
        let search = SBJAIFindPathsTool(context: toolContext)
        #expect(try await search.call(arguments: .init(query: "level")) == expected)
        let searchTrace = toolContext.trace.diagnostics(from: 0, attempt: 1).joined(separator: "\n")
        #expect(searchTrace.contains("5 invocations"))
        #expect(searchTrace.contains("findPaths"))
        #expect(trace.contains("4 invocations"))
        for name in ["readValue", "readKeys", "readDescription", "readCollectionState"] {
            #expect(trace.contains(name))
        }
        #expect(trace.contains("returned: " + expected))
        let failure = SBJSemanticReadResult.status(.unset)
        let mutationContext = testToolContext(snapshot, encoding: encoding)
        let leaf = SBJAIMutateValueTool(context: mutationContext) { _, _ in
            throw SBJLeafMutationError.resolution(failure)
        }
        let collection = SBJAIMutateCollectionTool(context: mutationContext) { _ in
            throw SBJLeafMutationError.resolution(failure)
        }
        #expect(try await leaf.call(arguments: .init(keyPath: [], value: "1")) == encoding.encodeReadResult(failure))
        #expect(try await collection.call(arguments: .init(keyPath: [], operation: "add", member: nil, position: nil, value: nil)) == encoding.encodeReadResult(failure))
        let mutations = mutationContext.trace.diagnostics(from: 0, attempt: 2).joined(separator: "\n")
        #expect(mutations.contains("2 invocations"))
        #expect(mutations.contains("mutateValue"))
        #expect(mutations.contains("mutateCollection"))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func traceRecordsZeroCallsAndThrownErrors() async throws {
        let trace = SBJAIToolTrace()
        #expect(trace.diagnostics(from: 0, attempt: 1) == ["Tool execution attempt 1: 0 invocations"])
        do {
            _ = try await trace.record(name: "probe", arguments: "[]") { throw CancellationError() }
            Issue.record("Expected cancellation")
        } catch is CancellationError { }
        let lines = trace.diagnostics(from: 0, attempt: 1).joined(separator: "\n")
        #expect(lines.contains("1 invocations"))
        #expect(lines.contains("cancelled"))
        trace.reset()
        #expect(trace.count == 0)
    }

}

private struct ResultProbeEncoding: SBJStructuralEncoding {
    private let base = SBJExpandedKeyPathEncoding()
    var name: String { "Test result probe" }
    var schemaInstructions: String { base.schemaInstructions }
    var keyPathInstructions: String { base.keyPathInstructions }
    var readInstructions: String { base.readInstructions }
    var documentInstructions: String { base.documentInstructions }
    var structureHeading: String { base.structureHeading }
    func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String { base.encodeKeyPaths(snapshot) }
    func encodeValue(_ value: SBJSemanticValue) -> String { base.encodeValue(value) }
    func encodeReadResult(_ result: SBJSemanticReadResult) -> String {
        "probe: " + result.renderPrompt(valueEncoder: encodeValue)
    }
}
#endif
