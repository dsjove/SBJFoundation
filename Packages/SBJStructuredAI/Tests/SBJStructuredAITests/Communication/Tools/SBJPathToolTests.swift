import Foundation
import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Executable path tooling")
struct SBJPathToolTests {
    private let capabilities: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations]

    @Test func strategiesProjectOnlyConnectedCapabilities() {
        #expect(SBJPathTool.available(strategy: .specialized, capabilities: capabilities).map(\.rawValue) == ["resolve", "describe", "read", "write", "remove", "insert", "move"])
        #expect(SBJPathTool.available(strategy: .consolidated, capabilities: capabilities).map(\.rawValue) == ["resolve", "describe", "read", "transform"])
        #expect(SBJPathTool.available(strategy: .hybrid, capabilities: capabilities).map(\.rawValue) == ["resolve", "describe", "read", "write", "ownership"])
        for strategy in [SBJAIToolingStrategy.specialized, .consolidated, .hybrid] {
            #expect(SBJPathTool.available(strategy: strategy, capabilities: [.staticDiscovery]) == [.resolve, .describe])
            #expect(SBJPathTool.available(strategy: strategy, capabilities: [.staticDiscovery, .runtimeReads]) == [.resolve, .describe, .read])
            #expect(SBJPathTool.available(strategy: strategy, capabilities: []).isEmpty)
        }
        #expect(SBJAIConfiguration().toolingStrategy == .consolidated)
        #expect(SBJAIConfiguration(toolingStrategy: .consolidated).toolingStrategy == .consolidated)
    }

    @Test func literalAndOrdinalPathsAndOwnership() throws {
        let path = SBJResolvedKeyPath(components: [.key("Ingredients"), .ordinal(3), .key("3")])
        #expect(try SBJPathTool.read.request(arguments: Data(#"{"path":[{"key":"Ingredients"},{"ordinal":3},{"key":"3"}]}"#.utf8)) == .read(path: path))
        let collection = SBJResolvedKeyPath(keys: ["Ingredients"])
        #expect(try SBJPathTool.remove.request(arguments: Data(#"{"path":[{"key":"Ingredients"}],"member":{"ordinal":2}}"#.utf8)) == .transform([.removeMember(collection: collection, member: .ordinal(2))]))
        #expect(try SBJPathTool.remove.request(arguments: Data(#"{"path":[{"key":"Ingredients"}]}"#.utf8)) == .transform([.remove(path: collection)]))
        #expect(try SBJPathTool.insert.request(arguments: Data(#"{"path":[{"key":"Ingredients"}],"destination":{"kind":"last"}}"#.utf8)) == .transform([.insert(collection: collection, destination: .last, value: nil)]))
    }

    @Test func consolidatedAndSpecializedUseSameSemanticOperations() throws {
        let collection = SBJResolvedKeyPath(keys: ["Ingredients"])
        let move = SBJSemanticTransformation.move(collection: collection, member: .key("Salt"), destination: .first)
        let write = SBJSemanticTransformation.write(path: .init(keys: ["Servings"]), value: .signed(6))
        #expect(try SBJPathTool.move.request(arguments: Data(#"{"path":[{"key":"Ingredients"}],"member":{"key":"Salt"},"destination":{"kind":"first"}}"#.utf8)) == .transform([move]))
        #expect(try SBJPathTool.transform.request(arguments: Data(#"{"operations":[{"operation":"move","path":[{"key":"Ingredients"}],"member":{"key":"Salt"},"destination":{"kind":"first"}},{"operation":"write","path":[{"key":"Servings"}],"value":{"kind":"signed","value":"6"}}]}"#.utf8)) == .transform([move, write]))
        #expect(try SBJPathTool.ownership.request(arguments: Data(#"{"operations":[{"operation":"move","path":[{"key":"Ingredients"}],"member":{"key":"Salt"},"destination":{"kind":"first"}}]}"#.utf8)) == .transform([move]))
    }

    @Test func decoderDoesNotOverrideConfiguredTransportByteLimit() throws {
        let literal = String(repeating: "a", count: 17_000)
        let data = try JSONSerialization.data(withJSONObject: ["keys": [literal]])
        #expect(try SBJPathTool.resolve.request(arguments: data) == .resolve(keys: [literal]))
    }

    @Test func malformedAndUnadvertisedArgumentsAreRejected() {
        let cases: [(SBJPathTool, String)] = [
            (.read, #"{"path":[{"ordinal":0}]}"#),
            (.read, #"{"path":[{"key":"3","ordinal":3}]}"#),
            (.read, #"{"path":[],"referenceID":"fabricated"}"#),
            (.insert, #"{"path":[],"destination":{"kind":"up"}}"#),
            (.move, #"{"path":[],"member":{"ordinal":1},"destination":{"kind":"first","ordinal":2}}"#),
            (.transform, #"{"operations":[]}"#),
            (.ownership, #"{"operations":[{"operation":"write","path":[],"value":{"kind":"signed","value":"1"}}]}"#)
        ]
        for (tool, json) in cases {
            #expect(throws: (any Error).self) { try tool.request(arguments: Data(json.utf8)) }
        }
    }
}

#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels

@Suite("Native path registration and relay")
@MainActor
struct SBJNativePathToolTests {
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func nativeToolsAndGuidedSchemasCoverEachStrategy() throws {
        for strategy in [SBJAIToolingStrategy.specialized, .consolidated, .hybrid] {
            let definitions = SBJPathTool.available(strategy: strategy, capabilities: [.staticDiscovery, .runtimeReads, .mutations]).map(\.definition)
            let tools = try SBJNativeTools(definitions: definitions, relay: SBJNativeToolRelay())
            #expect(tools.map { $0.name } == definitions.map(\.name))
            let decision = try SBJNativeGuidedDecision(definitions: definitions)
            #expect(!decision.auditDescription.contains("Decision_search"))
        }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func nativeRelayProducesCanonicalRequest() async throws {
        let relay = SBJNativeToolRelay()
        var lifecycleMessages: [String] = []
        let activation = relay.begin({ call in
            #expect(call.name == "resolve")
            let request = try? SBJPathTool.resolve.request(arguments: call.arguments)
            #expect(request == .resolve(keys: ["Name"]))
            return "authoritative evidence"
        }, observe: { observation in
            switch observation {
            case .lifecycle(let message): lifecycleMessages.append(message)
            default: Issue.record("Unexpected native relay observation: \(observation)")
            }
        })
        defer { relay.end(activation) }
        let tool = SBJNativePathResolveTool(relay: relay)
        #expect(try await tool.call(arguments: .init(keys: ["Name"])) == "authoritative evidence")
        #expect(lifecycleMessages.count == 3)
        #expect(lifecycleMessages.allSatisfy { $0.contains("resolve") })
    }
}
#endif
