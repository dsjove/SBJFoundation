#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import Testing
@testable import SBJStructuredAI

@Suite("Native guided generation contract")
@MainActor
struct SBJNativeGuidedDecisionTests {
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func capabilityScopedNativeTools() throws {
        let definitions = [SBJPathTool.describe, .resolve, .read].map(\.definition)
        let tools = try SBJNativeTools(definitions: definitions, relay: SBJNativeToolRelay())
        #expect(tools.map { $0.name } == definitions.map(\.name))
        #expect(!tools.contains { $0.name == "transform" || $0.name == "write" })
        let empty = try SBJNativeTools(definitions: [], relay: SBJNativeToolRelay())
        #expect(empty.isEmpty)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func constructsCapabilitySpecificSchemas() throws {
        let describe = try SBJNativeGuidedDecision(definitions: [SBJPathTool.describe.definition])
        #expect(describe.auditDescription.contains("Decision_describe"))
        #expect(!describe.auditDescription.contains("Decision_transform"))
        let readOnly = try SBJNativeGuidedDecision(definitions: [SBJPathTool.describe, .resolve, .read].map(\.definition))
        #expect(readOnly.auditDescription.contains("Decision_read"))
        #expect(!readOnly.auditDescription.contains("Decision_transform"))
        // In particular, the composed schema must accept all shared argument types.
        _ = try SBJNativeGuidedDecision(definitions: SBJPathTool.allCases.map(\.definition))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func responseAndDescriptionAreExclusiveAndTyped() throws {
        let decision = try SBJNativeGuidedDecision(definitions: [SBJPathTool.describe.definition])
        let response = try decision.output(GeneratedContent(json: #"{"response":"Hello!"}"#))
        guard case .text(let text) = response else { Issue.record("Expected a User response"); return }
        #expect(text == "Hello!")
        let output = try decision.output(GeneratedContent(json: #"{"describe":{"path":[]}}"#))
        guard case .toolCalls(let calls) = output else { Issue.record("Expected a structural request"); return }
        let call = try #require(calls.first)
        #expect(calls.count == 1)
        #expect(call.name == "describe")
        #expect(try SBJPathTool.describe.request(arguments: call.arguments) == .describe(path: .init(keys: [])))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func semanticArgumentValidationBelongsToSharedDispatcher() throws {
        let decision = try SBJNativeGuidedDecision(definitions: [SBJPathTool.describe.definition])
        let result = try decision.output(GeneratedContent(json: #"{"describe":{"path":[{"ordinal":0}]}}"#))
        guard case .toolCalls(let calls) = result else { Issue.record("Expected typed request"); return }
        let call = try #require(calls.first)
        #expect(throws: (any Error).self) { try SBJPathTool.describe.request(arguments: call.arguments) }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func invalidDecisionsNeverBecomeToolCalls() throws {
        let decision = try SBJNativeGuidedDecision(definitions: [SBJPathTool.describe.definition])
        for json in [#"{"response":"Hello!","describe":{"path":[]}}"#,
                     #"{"read":{"path":[]}}"#,
                     #"{"response":" "}"#,
                     #"{}"#] {
            #expect(throws: (any Error).self) { try decision.output(GeneratedContent(json: json)) }
        }
    }
}
#endif
