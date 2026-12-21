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
                return .toolCalls([.init(id: "transform-1", name: "transform", arguments: payload)])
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
        }, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
        let assistant = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery), toolingStrategy: .consolidated, toolScope: .full))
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
        for disclosure in [SBJAIKnowledgeIntegration.InitialDisclosure.discovery, .vocabulary(options: .testVocabulary(aliases: true))] {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            provider.measuredRegistrationTokens = 500
            provider.measuredTextTokens = 30
            let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
                configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: disclosure), toolingStrategy: .specialized))
            let prompt = "Hello"
            try await assistant.send(prompt)
            let input = try #require(provider.sessions.first?.inputs.first)
            #expect(input.messages.count == 1)
            guard case .user(let delivered)? = input.messages.first else {
                Issue.record("Expected the unwrapped user message"); continue
            }
            #expect(delivered == prompt)
            let registration = try #require(provider.configurations.first)
            #expect(registration.instructions.contains("DataDefinition") == (disclosure == .vocabulary(options: .testVocabulary(aliases: true))))
            #expect(!registration.instructions.contains("Information Source"))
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
                return .toolCalls([.init(id: "meaning", name: "describe", arguments: path)])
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
            configuration: .testFixture(model: .provider(provider), toolingStrategy: .specialized))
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
            configuration: .testFixture(model: .provider(provider), knowledgeIntegration: SBJAIConfiguration().knowledgeIntegration, toolingStrategy: .specialized))
        try await assistant.send("Hello")
        let registration = try #require(provider.configurations.first)
        let input = try #require(provider.sessions.first?.inputs.first)
        #expect(provider.registrationMeasurements == 1)
        #expect(registration.instructions.contains("Finishing ingredient:"))
        #expect(registration.instructions.contains("DataDefinition"))
        #expect(!registration.instructions.contains("Information Source"))
        #expect(input.messages.count == 1)
        #expect(registration.tools.map(\.name) == ["resolve", "describe"])
        #expect(assistant.audit().events.contains { $0.payload.contains("effective: dataDefinition") })
    }

    @Test func guidedResolutionUsesLiveMembersAndRefinesGroupedCandidates() async throws {
        let catalog = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64).catalog
        let ingredients = try #require(catalog.declarations.first { $0.path == [.property("ingredients")] }).primaryName
        let quantity = try #require(catalog.declarations.first { $0.path == [.property("ingredients"), .member, .property("quantity")] }).primaryName
        let document = Document()
        let name = document.content.ingredients[0].name
        let target = [ingredients, name, quantity]
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredTextTokens = 20
        provider.measuredRegistrationTokens = 2000
        let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commits += 1 },
            authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
        provider.responseScript = { _, exchange, input in
            func request(_ tool: String, _ args: [String: Any]) throws -> SBJAIModelOutput {
                .toolCalls([.init(id: "step-\(exchange)", name: tool,
                                  arguments: try JSONSerialization.data(withJSONObject: args))])
            }
            func evidence() throws -> String {
                guard case .toolResult(_, let text)? = input.messages.first else {
                    throw SBJAIError.unexpectedModelOutput
                }
                return text
            }
            switch exchange {
            case 1:
                return try request("resolve", ["keys": [ingredients, "unrecognized member", quantity]])
            case 2:
                let grouped = try evidence()
                #expect(grouped.contains("unrecognizedKeys"))
                #expect(grouped.contains("unrecognized member"))
                #expect(grouped.contains(name))
                return try request("resolve", ["keys": target])
            case 3:
                let exact = try evidence()
                let first = try #require(exact.split(separator: "\n")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .first { $0.hasPrefix("- {") })
                let candidate = try #require(JSONSerialization.jsonObject(with: Data(first.dropFirst(2).utf8)) as? [String: Any])
                #expect(candidate["path"] as? [String] == target)
                #expect(candidate["resolved"] as? Bool == true)
                #expect(candidate["weight"] as? Double == 1.0)
                #expect(candidate["unmatchedKeys"] == nil)
                return try request("describe", ["path": target.map { ["key": $0] }])
            case 4:
                let description = try evidence()
                #expect(description.contains(quantity))
                #expect(description.contains("nomenclature"))
                return .text("Resolved path: " + target.joined(separator: " / "))
            default: throw SBJAIError.unexpectedModelOutput
            }
        }
        let responseLimit = 512
        let subject = SBJAssistant(host: host, configuration: .testFixture(
            model: .provider(provider), communication: .guided,
            resourceLimits: .testFixture(maximumResponseTokens: responseLimit)))
        try await subject.send("Resolve a quantity.")
        let registration = try #require(provider.configurations.first)
        #expect(registration.tools.map(\.name) == ["resolve", "describe"])
        #expect(registration.instructions.contains("DataDefinition"))
        #expect(registration.maximumResponseTokens == responseLimit)
        #expect(subject.messages.last?.text.contains(name) == true)
        #expect(subject.audit().events.filter { $0.kind == .actorResponse }.count == 3)
        #expect(document.commits == 0)
    }

    @Test func autonomousResolutionReturnsEvidenceInsideSingleProviderExchange() async throws {
        let document = Document()
        let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        let ingredients = try #require(source.catalog.declarations.first { $0.path == [.property("ingredients")] }).primaryName
        let name = document.content.ingredients[0].name
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 2000
        provider.measuredTextTokens = 20
        provider.callbackScript = { _, execute in
            let first = try JSONSerialization.data(withJSONObject: ["keys": [ingredients, name]])
            let reply = try await execute(.init(id: "resolve-1", name: "resolve", arguments: first))
            #expect(reply.contains(name))
            let second = try JSONSerialization.data(withJSONObject: ["path": [[ "key": ingredients ], [ "key": name ]]])
            let description = try await execute(.init(id: "describe-1", name: "describe", arguments: second))
            #expect(description.contains(name))
            #expect(description.contains("nomenclature"))
            return .text("Resolved: " + ingredients + " / " + name)
        }
        let assistant = SBJAssistant(host: SBJAIHost(read: { document.read() }, commit: nil, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .prohibited }), configuration: .testFixture(model: .provider(provider), communication: .autonomous))
        try await assistant.send("Resolve this ingredient.")
        #expect(provider.sessions.first?.exchanges == 1)
        #expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 2)
        #expect(assistant.messages.last?.text.contains(name) == true)
    }

    @Test func cancellationAfterToolEvidenceRejectsLateProviderCompletion() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 1000
        provider.measuredTextTokens = 1
        provider.suspendAfterCallback = true
        provider.callbackScript = { _, execute in
            let result = try await execute(.init(id: "resolve", name: "resolve", arguments: Data(#"{"keys":["Servings"]}"#.utf8)))
            #expect(result.contains("candidates"))
            return .text("Late response")
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
            model: .provider(provider), communication: .autonomous))
        let stream = assistant.events()
        let manager = SBJAssistantViewModel(
            assistant: assistant,
            options: .init(hasSpeechToggle: false, hasMicrophoneToggle: false, hasDiagnostics: true,
                hasShareDialog: true, hasFeedbackDialog: true, simpleCommands: true,
                hasResetButton: true, allowsTextInput: true, hasSearch: false),
            vocabulary: .init(overrides: [:]), speechInput: nil, speechOutput: nil, displayError: { $0 })
        let pending = Task { try await assistant.send("Resolve servings") }
        defer { provider.sessions.forEach { $0.resumeResponse() } }
        for _ in 0..<200 {
            if provider.sessions.first?.isResponding == true { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        let old = try #require(provider.sessions.first)
        try #require(old.isResponding)
        #expect(assistant.progress == .waitingForModel)
        #expect(manager.progressTitle == manager.vocabulary.waitingForModel.title)
        assistant.cancel()
        await #expect(throws: CancellationError.self) { try await pending.value }
        #expect(old.isResponding)
        #expect(assistant.progress == nil)
        var iterator = stream.makeAsyncIterator()
        var phases: [SBJAssistantProgress] = []
        var communicated = false
        while let event = await iterator.next() {
            if case .progressChanged(let phase?) = event { phases.append(phase) }
            if case .activityChanged(.communicating) = event { communicated = true }
            if case .activityChanged(.idle) = event, communicated { break }
        }
        #expect(phases.suffix(3).elementsEqual([.resolving, .returningEvidence, .waitingForModel]))
        #expect(assistant.audit().events.contains { $0.kind == .encodedEvidence })
        #expect(assistant.audit().events.contains { $0.kind == .lifecycle && $0.payload == "Controlled tool callback entered." })
        #expect(assistant.audit().events.contains { $0.kind == .lifecycle && $0.payload == "Controlled tool callback returned." })
        provider.callbackScript = nil
        provider.suspendAfterCallback = false
        try await assistant.send("Replacement")
        old.resumeResponse()
        await Task.yield()
        #expect(assistant.messages.last?.text == "Response 1")
        #expect(assistant.progress == nil)
        #expect(!assistant.messages.contains { $0.text == "Late response" })
    }

    @Test func guidedContinuationCanExceedFormerHardcodedExchangeLimit() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 1000
        provider.measuredTextTokens = 1
        provider.responseScript = { _, exchange, _ in
            if exchange > 18 { return .text("Completed") }
            let arguments = try JSONSerialization.data(withJSONObject: ["keys": ["unknown-\(exchange)"]])
            return .toolCalls([.init(id: "call-\(exchange)", name: "resolve", arguments: arguments)])
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
            model: .provider(provider), communication: .guided, resourceLimits: .testFixture(maximumToolCalls: 18)))
        try await assistant.send("Resolve")
        #expect(provider.sessions.first?.exchanges == 19)
        #expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 18)
        #expect(assistant.messages.last?.text == "Completed")
    }

    @Test func configuredToolLimitIsSharedByGuidedAndCallbackExecution() async throws {
        let document = Document()
        for mode in [SBJAICommunication.autonomous, .guided] {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            provider.measuredRegistrationTokens = 1000
            provider.measuredTextTokens = 1
            let first = SBJAIToolCall(id: "one", name: "resolve", arguments: Data(#"{"keys":["Servings"]}"#.utf8))
            let second = SBJAIToolCall(id: "two", name: "resolve", arguments: Data(#"{"keys":["Ingredients"]}"#.utf8))
            if mode == .autonomous {
                provider.callbackScript = { _, execute in
                    _ = try await execute(first)
                    _ = try await execute(second)
                    return .text("Unexpected")
                }
            } else {
                provider.responseScript = { _, exchange, _ in .toolCalls([exchange == 1 ? first : second]) }
            }
            let assistant = SBJAssistant(host: SBJAIHost(read: { document.read() }, commit: nil, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .prohibited }), configuration: .testFixture(
                model: .provider(provider), communication: mode, resourceLimits: .testFixture(maximumToolCalls: 1)))
            await #expect(throws: SBJAIError.communicationLimit) { try await assistant.send("Resolve") }
            #expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 1)
        }
    }

    @Test func configuredArgumentByteLimitGatesBeforeActorDispatch() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 1000
        provider.measuredTextTokens = 1
        let call = SBJAIToolCall(id: "large", name: "resolve", arguments: Data(#"{"keys":["Servings"]}"#.utf8))
        provider.callbackScript = { _, execute in
            _ = try await execute(call)
            return .text("Unexpected")
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
            model: .provider(provider), communication: .autonomous, resourceLimits: .testFixture(maximumArgumentBytes: 4)))
        await #expect(throws: SBJAIError.communicationLimit) { try await assistant.send("Resolve") }
        #expect(assistant.audit().events.filter { $0.kind == .actorRequest }.isEmpty)
    }

    @Test func resolutionScopeRejectsUnregisteredReadEvenWithLiveEditableHost() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 2000
        provider.measuredTextTokens = 20
        let document = Document()
        let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commits += 1 },
            authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
        provider.responseScript = { _, exchange, input in
            if exchange == 1 {
                return .toolCalls([.init(id: "forbidden", name: "read", arguments: Data(#"{"path":[]}"#.utf8))])
            }
            guard case .toolResult(_, let text)? = input.messages.first else { throw SBJAIError.unexpectedModelOutput }
            #expect(text.contains("unauthorized"))
            return .text("Not available")
        }
        let subject = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider)))
        try await subject.send("Read the document")
        #expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
        #expect(subject.audit().events.filter { $0.kind == .actorRequest }.isEmpty)
        #expect(document.commits == 0)
    }

    @Test func toolScopeAndResponseLimitAreExplicitProviderConfiguration() async throws {
        let document = Document()
        let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commits += 1 },
            authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
        for (scope, expected) in [
            (SBJAIToolScope.resolution, ["resolve", "describe"]),
            (.readOnly, ["resolve", "describe", "read"]),
            (.full, ["resolve", "describe", "read", "transform"])
        ] {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            provider.measuredRegistrationTokens = 2000
            provider.measuredTextTokens = 20
            let subject = SBJAssistant(host: host, configuration: .testFixture(
                model: .provider(provider), toolScope: scope,
                resourceLimits: .testFixture(maximumResponseTokens: 321)
            ))
            try await subject.send("Hello")
            #expect(provider.configurations.first?.tools.map(\.name) == expected)
            #expect(provider.configurations.first?.maximumResponseTokens == 321)
        }
    }

    @Test func staticPathSessionDoesNotAdvertiseReadOrTransform() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 500
        provider.measuredTextTokens = 30
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery), toolingStrategy: .specialized))
        try await assistant.send("Hello")
        #expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
    }
}
#endif
