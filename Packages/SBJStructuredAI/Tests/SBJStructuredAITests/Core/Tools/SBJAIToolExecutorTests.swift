import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Provider-neutral tool execution")
struct SBJAIToolExecutorTests {
    @Test func readWithoutModel() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let level = String(try #require(snapshot.declaredName(for: [.field("level")])))
        let trace = SBJAIToolTrace()
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { true },
                                              structuralEncoding: SBJExpandedKeyPathEncoding(), trace: trace,
                                              leafMutation: { _, _ in "status: denied" }, collectionMutation: { _ in "status: denied" })
        #expect(request.toolIDs.map(\.rawValue) == ["readValue", "readKeys", "readDescription", "readCollectionState", "findPaths", "discoverStructure", "findMembers", "mutateValue", "mutateCollection"])
        let executor = request.executor(tokenCount: { _ in nil }, contextCapacity: { nil })
        let result = try await executor.execute(.readValue([level]), diagnosticArguments: level)
        #expect(result == "value: 9")
        #expect(trace.count == 1)
        let rejected = try await executor.execute(.mutateValue([level], "12"), diagnosticArguments: level)
        #expect(rejected == "status: denied")
    }

    @Test func portableToolRegistrationAndInvocation() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let level = String(try #require(snapshot.declaredName(for: [.field("level")])))
        let trace = SBJAIToolTrace()
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { true },
            structuralEncoding: SBJExpandedKeyPathEncoding(), trace: trace, leafMutation: { _, _ in "status: denied" }, collectionMutation: { _ in "status: denied" })
        let tools = try request.portableTools(tokenCount: { _ in nil }, contextCapacity: { nil })
        #expect(tools.map { $0.descriptor.name } == ["readValue", "readKeys", "readDescription", "readCollectionState", "findPaths", "discoverStructure", "findMembers", "mutateValue", "mutateCollection"])
        let read = try #require(tools.first)
        let arguments = try JSONSerialization.data(withJSONObject: ["keyPath": [level]])
        #expect(try await read.call(arguments: arguments) == "value: 9")
        #expect(trace.count == 1)
        await #expect(throws: SBJAIToolInvocation.ArgumentError.self) {
            try await read.call(arguments: Data(#"{"keyPath":[],"value":"unexpected"}"#.utf8))
        }
        #expect(trace.count == 1)
    }

    @Test func staleAndOversizedResults() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let level = String(try #require(snapshot.declaredName(for: [.field("level")])))
        let encoding = SBJExpandedKeyPathEncoding()
        for current in [true, false] {
            let context = SBJAIToolContext(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { current }, structuralEncoding: encoding,
                                           trace: SBJAIToolTrace(), tokenCount: { _ in 11 }, contextCapacity: { 100 })
            let executor = SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            let result = try await executor.execute(.readValue([level]), diagnosticArguments: level)
            #expect(result == encoding.encodeReadResult(.error(current ? SBJAINativeToolGuidance.resultTooLarge : SBJAINativeToolGuidance.staleToolResult)))
        }
    }

    @Test func portableContracts() throws {
        let id = SBJAIToolID.mutateCollection
        let schema = try #require(JSONSerialization.jsonObject(with: id.jsonArgumentSchema()) as? [String: Any])
        #expect(schema["required"] as? [String] == ["keyPath", "operation"])
        #expect(id.fields.map(\.name) == ["keyPath", "operation", "member", "position", "value"])
        let call = try SBJAIToolInvocation.decode(id: id, json: Data(#"{"keyPath":["Items"],"operation":"insert","position":2}"#.utf8))
        guard case .mutateCollection(let request) = call else { Issue.record("Incorrect invocation"); return }
        #expect(request.position == 2)
        #expect(request.value == nil)
        #expect(throws: SBJAIToolInvocation.ArgumentError.self) {
            try SBJAIToolInvocation.decode(id: .readValue, json: Data(#"{"keyPath":[],"value":"unexpected"}"#.utf8))
        }
        #expect(throws: SBJAIToolInvocation.ArgumentError.self) {
            try SBJAIToolInvocation.decode(id: .mutateValue, json: Data(#"{"keyPath":[]}"#.utf8))
        }
    }

    @Test func mutationDelegatesToExistingProposalHandlers() async throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        let request = SBJAISessionToolsRequest(snapshot: snapshot, semanticMatching: SBJAILexicalSemanticMatching(), isCurrent: { true },
                                              structuralEncoding: SBJExpandedKeyPathEncoding(), trace: SBJAIToolTrace(),
                                              leafMutation: { path, value in path.joined(separator: ".") + "=" + value },
                                              collectionMutation: { $0.operation })
        #expect(request.toolIDs == SBJAIToolID.allCases)
        let executor = request.executor(tokenCount: { _ in nil }, contextCapacity: { nil })
        let leaf = try await executor.execute(.mutateValue(["Level"], "12"), diagnosticArguments: "test")
        #expect(leaf == "Level=12")
        let collection = try await executor.execute(.mutateCollection(.init(keyPath: ["Items"], operation: "count", member: nil, position: nil, value: nil)), diagnosticArguments: "test")
        #expect(collection == "count")
    }
}
