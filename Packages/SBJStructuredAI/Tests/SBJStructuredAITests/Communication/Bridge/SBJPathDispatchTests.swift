#if DEBUG
import Foundation
import SBJStructure
import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Resolved-path assistant dispatch")
@MainActor
struct SBJPathDispatchTests {
    @MainActor private final class Document {
        var content = SBJStructureSampleModel()
        var revision = 1
        var commits = 0
        func read() -> SBJStructuralDocument<SBJStructureSampleModel> {
            .init(id: "path-dispatch", revision: revision, content: content, isolation: .valueSemantic, allowsEditing: true)
        }
    }

    @Test func registeredConsolidatedToolStagesAndCommitsThroughHostReview() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 500
        provider.measuredTextTokens = 30
        let document = Document()
        let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        let title = try #require(source.catalog.declarations.first { $0.path == [.property("servings")] }).primaryName
        let operation: [String: Any] = ["operation": "write", "path": [["key": title]], "value": ["kind": "signed", "value": "6"]]
        let payload = try JSONSerialization.data(withJSONObject: ["operations": [operation]])
        provider.responseScript = { _, exchange, input in
            if exchange == 1 {
                return .toolCalls([.init(id: "transform-1", name: "transform", arguments: payload)], accompanyingText: nil)
            }
            guard case .toolResult(let id, let evidence)? = input.messages.first else {
                Issue.record("Expected authoritative path result")
                return .text("Missing result")
            }
            #expect(id == "transform-1")
            #expect(evidence.contains("awaitingReview"))
            return .text("Awaiting review")
        }
        let host = SBJAIHost(read: { document.read() }, commit: { candidate, _ in
            document.content = candidate; document.revision += 1; document.commits += 1
        })
        let assistant = SBJAssistant(host: host, configuration: .init(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery), toolingStrategy: .consolidated))
        try await assistant.send("Set servings to six")
        #expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe", "read", "transform"])
        let review = try #require(assistant.pendingReview)
        #expect(document.commits == 0)
        try await assistant.review(review.id, decision: .approve)
        #expect(document.commits == 1)
        #expect(document.content.servings == 6)
        #expect(assistant.pendingReview == nil)
    }

    @Test func discoveryAndDataDefinitionDoNotWrapTheInitialUserMessage() async throws {
        for disclosure in [SBJAIKnowledgeIntegration.InitialDisclosure.discovery, .vocabulary()] {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            provider.measuredRegistrationTokens = 500
            provider.measuredTextTokens = 30
            let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
                configuration: .init(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: disclosure), toolingStrategy: .specialized))
            let prompt = "Hello"
            try await assistant.send(prompt)
            let input = try #require(provider.sessions.first?.inputs.first)
            #expect(input.messages.count == 1)
            guard case .user(let delivered)? = input.messages.first else {
                Issue.record("Expected the unwrapped user message"); continue
            }
            #expect(delivered == prompt)
        }
    }

    @Test func declarationDiscoveryDeliversMeaningForModelSynthesisWithoutRuntimeValues() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 500
        provider.measuredTextTokens = 20
        let path = try JSONSerialization.data(withJSONObject: ["path": []])
        let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        let response = source.respond(toPath: .describe(path: SBJResolvedKeyPath(keys: [])))
        guard case .describe = response else {
            Issue.record("Expected static declaration description"); return
        }
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false),
            context: .init(nomenclature: .essential, maximumUTF8Bytes: 256 * 1024))
        let expectedEvidence = try encoder.encode(response).text
        provider.responseScript = { _, exchange, input in
            switch exchange {
            case 1:
                return .toolCalls([.init(id: "meaning", name: "describe", arguments: path)], accompanyingText: nil)
            case 2:
                guard case .toolResult(let id, let evidence)? = input.messages.first else {
                    Issue.record("Expected declaration evidence for the model")
                    return .text("Missing evidence")
                }
                #expect(id == "meaning")
                // Verify dispatch preserves the authoritative static evidence,
                // independently of the encoder's choice of YAML key quoting.
                #expect(evidence == expectedEvidence)
                #expect(!evidence.contains("stock-001"))
                return .text("A recipe has declared ingredients and preparation information.")
            default:
                Issue.record("Discovery required an unnecessary additional exchange")
                return .text("Unexpected exchange")
            }
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .init(model: .provider(provider), toolingStrategy: .specialized))
        try await assistant.send("What information do you keep?")
        #expect(provider.sessions.first?.exchanges == 2)
        #expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
    }

    @Test func defaultIntegrationPrefersVocabularyWithinMeasuredResources() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 2700
        provider.measuredTextTokens = 20
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .init(model: .provider(provider), toolingStrategy: .specialized))
        try await assistant.send("Hello")
        let registration = try #require(provider.configurations.first)
        let input = try #require(provider.sessions.first?.inputs.first)
        #expect(provider.registrationMeasurements == 1)
        #expect(registration.instructions.contains("Finishing ingredient: [Garnish, Topping]"))
        #expect(input.messages.count == 1)
        #expect(registration.tools.map(\.name) == ["resolve", "describe"])
        #expect(assistant.audit().events.contains { $0.payload.contains("effective: dataDefinition") })
    }

    @Test func staticPathSessionDoesNotAdvertiseReadOrTransform() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 500
        provider.measuredTextTokens = 30
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .init(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery), toolingStrategy: .specialized))
        try await assistant.send("Hello")
        #expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
    }
}
#endif
