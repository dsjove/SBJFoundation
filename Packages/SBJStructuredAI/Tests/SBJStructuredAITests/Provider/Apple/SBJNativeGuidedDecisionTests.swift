#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import Testing
@testable import SBJStructuredAI

@Suite("Native guided generation contract")
@MainActor
struct SBJNativeGuidedDecisionTests {
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func defaultCommunicationUsesCapabilityScopedNativeTools() throws {
        #expect(SBJAIConfiguration().communication == .autonomous)
        let definitions = [SBJStructuralTool.discover, .resolve, .read].map(\.definition)
        let tools = try SBJNativeTools(definitions: definitions, relay: SBJNativeToolRelay())
        #expect(tools.map { $0.name } == definitions.map(\.name))
        #expect(!tools.contains { $0.name == "mutate" || $0.name == "command" })
        let empty = try SBJNativeTools(definitions: [], relay: SBJNativeToolRelay())
        #expect(empty.isEmpty)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func constructsCapabilitySpecificSchemas() throws {
        let discover = try SBJNativeGuidedDecision(definitions: [SBJStructuralTool.discover.definition])
        #expect(discover.auditDescription.contains("Decision_discover"))
        #expect(!discover.auditDescription.contains("Decision_mutate"))
        let readOnly = try SBJNativeGuidedDecision(definitions: [SBJStructuralTool.discover, .resolve, .read].map(\.definition))
        #expect(readOnly.auditDescription.contains("Decision_read"))
        #expect(!readOnly.auditDescription.contains("Decision_command"))
        // In particular, the composed schema must accept all shared argument types.
        _ = try SBJNativeGuidedDecision(definitions: SBJStructuralTool.allCases.map(\.definition))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func responseAndDiscoveryAreExclusiveAndTyped() throws {
        let decision = try SBJNativeGuidedDecision(definitions: [SBJStructuralTool.discover.definition])
        let response = try decision.output(GeneratedContent(json: #"{"response":"Hello!"}"#))
        guard case .text(let text) = response else { Issue.record("Expected a User response"); return }
        #expect(text == "Hello!")
        let output = try decision.output(GeneratedContent(json: #"{"discover":{"action":"roots"}}"#))
        guard case .toolCalls(let calls, let accompanyingText) = output else { Issue.record("Expected a structural request"); return }
        let call = try #require(calls.first)
        #expect(calls.count == 1)
        #expect(accompanyingText == nil)
        #expect(call.name == "discover")
        let arguments = try JSONDecoder().decode(SBJWireDiscovery.self, from: call.arguments)
        #expect(arguments.action == .roots)
        #expect(arguments.declarationID == nil)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func invalidDecisionsNeverBecomeToolCalls() throws {
        let decision = try SBJNativeGuidedDecision(definitions: [SBJStructuralTool.discover.definition])
        for json in [#"{"response":"Hello!","discover":{"action":"roots"}}"#,
                     #"{"read":{"projection":"value","declarationID":0}}"#,
                     #"{"discover":{"declarationID":0,"kind":"schema","nomenclature":"essential"}}"#,
                     #"{"response":" "}"#,
                     #"{}"#] {
            #expect(throws: (any Error).self) { try decision.output(GeneratedContent(json: json)) }
        }
    }
}
#endif
