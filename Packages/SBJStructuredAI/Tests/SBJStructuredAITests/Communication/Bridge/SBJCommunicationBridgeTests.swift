import SBJStructuredSemantics
import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Communication resources")
struct SBJCommunicationResourceTests {
    @Test func automaticDisclosureReservesDialogueAndUnknownCountsRemainUnknown() {
        let measured = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 100)
        #expect(measured.fitsInitial(overhead: 1800, initialContextBytes: 900, automatic: true, schema: .catalog))
        #expect(!measured.fitsInitial(overhead: 2200, initialContextBytes: 900, automatic: true, schema: .catalog))
        #expect(measured.fitsInitial(overhead: 2200, initialContextBytes: 900, automatic: false, schema: nil))
        #expect(measured.evidenceTokens(overhead: 1800, occupied: 2500) == 728)
        let unknown = SBJCommunicationResourcePolicy(capacity: nil, promptTokens: nil)
        #expect(unknown.evidenceTokens(overhead: nil, occupied: nil) == nil)
        #expect(!unknown.fitsInitial(overhead: nil, initialContextBytes: 4096, automatic: true, schema: .catalog))
        #expect(unknown.fitsInitial(overhead: nil, initialContextBytes: 4096, automatic: false, schema: nil))
    }
    @Test func resourceCostsCannotOverflowOrFabricateKnownCapacity() {
        let measured = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: Int.max)
        #expect(!measured.fitsInitial(overhead: Int.max, initialContextBytes: 1, automatic: false, schema: nil))
        #expect(measured.evidenceTokens(overhead: Int.max, occupied: Int.max) == 0)
        #expect(measured.historyBudget(overhead: Int.max) == 0)
        #expect(measured.shouldReplace(occupied: Int.max, exchanges: 0))
        let unknown = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: nil)
        #expect(!unknown.shouldReplace(occupied: nil, exchanges: 11))
        #expect(unknown.shouldReplace(occupied: nil, exchanges: 12))
    }
}

#if DEBUG
import SBJStructure

@Suite("Integrated structural communication") @MainActor
struct SBJCommunicationBridgeTests {
    private let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
    private enum Failure: Error { case unexpectedExchange }

    private func ordinal(_ path: SBJDeclarationPath) throws -> Int {
        try #require(source.staticRecords.first { $0.declaration.path == path }).id.ordinal
    }

    private func call(_ name: String, _ id: String, _ arguments: [String: Any]) throws -> SBJAIModelOutput {
        let bytes = try JSONSerialization.data(withJSONObject: arguments, options: [.sortedKeys])
        return .toolCalls([.init(id: id, name: name, arguments: bytes)], accompanyingText: nil)
    }

    private func result(_ input: SBJAIModelInput, id: String) throws -> String {
        guard input.messages.count == 1, case .toolResult(let actual, let content) = input.messages[0], actual == id else { throw Failure.unexpectedExchange }
        return content
    }

    @Test func examplesAreOptionalWithoutChangingRegisteredCapabilities() async throws {
        for mode in [SBJAICommunication.autonomous, .guided] {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            for enabled in [false, true] {
                let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .init(model: .provider(provider), communication: mode, knowledgeIntegration: .init(initialDisclosure: .discovery), includesInstructionExamples: enabled))
                try await assistant.send("Hello")
            }
            let without = try #require(provider.configurations.first)
            let with = try #require(provider.configurations.last)
            #expect(without.tools == with.tools)
            #expect(without.communication == mode)
            #expect(with.communication == mode)
            #expect(!without.instructions.contains("Illustrative examples only"))
            #expect(with.instructions.contains("Illustrative examples only"))
            #expect(with.instructions.replacingOccurrences(of: "\n\nIllustrative examples only (not current evidence): a greeting needs a User response; a request for available declarations can use discover with action roots.", with: "") == without.instructions)
        }
    }

    @Test func dataDefinitionIsStaticInstructionVocabularyAndDoesNotCommunicateAddresses() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 900
        provider.measuredTextTokens = 20
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .init(model: .provider(provider), communication: .autonomous, knowledgeIntegration: .init(initialDisclosure: .vocabulary())))
        try await assistant.send("Hello")
        let configuration = try #require(provider.configurations.first)
        #expect(configuration.tools.map(\.name) == ["discover"])
        #expect(configuration.instructions.contains("Finishing ingredient: [Garnish, Topping]"))
        #expect(!configuration.instructions.contains("stock-001"))
        let session = try #require(provider.sessions.first)
        let input = try #require(session.inputs.first)
        let context = try #require(input.messages.compactMap { message -> String? in
            if case .context(let text) = message { return text }
            return nil
        }.first)
        #expect(context.contains("Root declaration ID: 0"))
        #expect(!context.contains("Finishing ingredient"))
    }

    @Test func rejectedExplicitDataDefinitionRetainsPreparationAuditWithoutRetry() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 4000
        provider.measuredTextTokens = 20
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .init(model: .provider(provider), communication: .autonomous, knowledgeIntegration: .init(initialDisclosure: .vocabulary())))
        await #expect(throws: SBJAIError.contextLimit) { try await assistant.send("Hello") }
        let events = assistant.audit().events
        let vocabulary = try #require(events.firstIndex { $0.payload.contains("dataDefinitionInstruction:\n") })
        let rejection = try #require(events.firstIndex { $0.payload.hasPrefix("Initial registration budget rejected") })
        #expect(vocabulary < rejection)
        let measurements = events.filter { $0.kind == .resourceMeasurement }
        #expect(measurements.count == 1)
        #expect(measurements.contains { $0.payload.contains("Model resources:\n") && $0.payload.contains("userPromptTokens: 20") })
        #expect(measurements.contains { $0.payload.contains("Initial budget:\n") && $0.payload.contains("initialTotalRequiredTokens: 4808") })
        #expect(measurements.first?.payload.hasPrefix("Resource statistics:") == true)
        #expect(measurements.first?.payload.contains("initialBudgetHeadroomTokens: -712") == true)
        #expect(measurements.first?.payload.contains("UTF8Bytes:") == false)
        #expect(events[vocabulary].payload.contains("Finishing ingredient: [Garnish, Topping]"))
        #expect(!events[vocabulary].payload.contains("stock-001"))
        #expect(events.contains { $0.payload.contains("combinedRegistrationTokens: 4000") })
        #expect(events.contains { $0.payload.contains("registrationAndInitialSchemaTokens: 4020") })
        #expect(events.contains { $0.payload.contains("dataDefinitionTokens: 20") })
        #expect(events.contains { $0.payload.contains("reservedResponseTokens: 768") })
        #expect(events.contains { $0.payload.contains("availableContextTokens: 0") })
        let requested = try #require(events.first { $0.payload.hasPrefix("Requested configuration:") })
        #expect(requested.payload.contains("Instruction revision: \(SBJAIInstructions.revision)"))
        #expect(requested.payload.contains("Tooling revision: \(SBJStructuralTool.revision)"))
        #expect(requested.payload.contains("Audit reporting revision: \(SBJAIAudit.reportingRevision)"))
        let prepared = try #require(events.first { $0.payload.hasPrefix("Prepared registration candidate") })
        #expect(prepared.id == events[vocabulary].id)
        #expect(events.filter { $0.payload.contains("Finishing ingredient: [Garnish, Topping]") }.count == 1)
        #expect(events.contains { $0.payload.contains("Requested communication: autonomous") })
        #expect(!events.contains { $0.kind == .sessionConfiguration || $0.kind == .providerInput })
        #expect(!events.contains { $0.payload.contains("retrying once") })
        #expect(provider.registrationMeasurements == 1)
        #expect(provider.sessions.isEmpty)
    }

    @Test func freshExplicitContextFailureDoesNotReplayIdenticalRegistration() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 900
        provider.measuredTextTokens = 20
        provider.responseScript = { _, _, _ in throw SBJAIError.contextLimit }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .init(model: .provider(provider), communication: .autonomous, knowledgeIntegration: .init(initialDisclosure: .vocabulary())))
        await #expect(throws: SBJAIError.contextLimit) { try await assistant.send("Hello") }
        #expect(provider.sessions.count == 1)
        #expect(provider.registrationMeasurements == 1)
        #expect(assistant.audit().events.contains { $0.payload.contains("Failure during provider inference") })
        #expect(!assistant.audit().events.contains { $0.payload.contains("retrying once") })
    }

    @Test func automaticRejectionAuditsVocabularyBeforeSelectingDiscovery() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 3150
        provider.measuredTextTokens = 20
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .init(model: .provider(provider), knowledgeIntegration: .init()))
        try await assistant.send("Hello")
        let events = assistant.audit().events
        #expect(events.contains { $0.payload.contains("dataDefinitionInstruction:\n") })
        #expect(events.contains { $0.payload.hasPrefix("Initial registration budget rejected") })
        #expect(events.contains { $0.payload.contains("Requested schema: automatic; effective: discovery") })
        #expect(provider.registrationMeasurements == 2)
        #expect(events.filter { $0.payload.hasPrefix("Prepared registration candidate") }.count == 2)
        #expect(events.contains { $0.payload.contains("Shared sections (candidate→baseline)") })
        #expect(events.filter { $0.payload.contains("Finishing ingredient: [Garnish, Topping]") }.count == 1)
        #expect(provider.sessions.count == 1)
    }

    @Test func discoveryContextIdentifiesConnectedRootWithoutDisclosingDescendants() async throws {
        do {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            provider.responseScript = { _, _, input in
                let context = try #require(input.messages.compactMap { message -> String? in
                    if case .context(let text) = message { return text }
                    return nil
                }.first)
                #expect(context.contains("Root declaration ID: 0"))
                #expect(context.contains("Root declaration type:"))
                #expect(context.contains("SBJStructureSampleModel"))
                #expect(context.contains(#""declarations": []"#))
                #expect(!context.contains("stock-001"))
                #expect(context.contains("Root declaration title:"))
                return .text("Ready")
            }
            let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
                configuration: .init(model: .provider(provider), communication: .guided,
                                     knowledgeIntegration: .init(initialDisclosure: .discovery)))
            try await assistant.send("Hello")
            #expect(provider.configurations.first?.tools.map(\.name) == ["discover"])
        }
    }

    @Test func multiStepDiscoveryAndReadDeliverActualEvidenceInBothModes() async throws {
        let id = try ordinal([.property("servings")])
        let modes: [SBJAICommunication] = [.autonomous, .guided]
        for mode in modes {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            var sample = SBJStructureSampleModel(); sample.servings = 6
            let current = sample
            var reads = 0
            let host = SBJAIHost(read: {
                reads += 1
                return .init(id: "recipe", revision: 7, content: current)
            })
            provider.responseScript = { _, exchange, input in
                switch exchange {
                case 1:
                    #expect(input.messages.contains { if case .context(let text) = $0 { return text.contains("Initial static schema") && !text.contains("stock-001") }; return false })
                    return try call("discover", "find", ["action": "match", "components": ["servings"], "limit": 1])
                case 2:
                    let evidence = try result(input, id: "find")
                    #expect(evidence.contains("servings"))
                    #expect(evidence.contains("\"id\": \(id)"))
                    return try call("read", "read-servings", ["declarationID": id, "projection": "value", "limit": 1])
                case 3:
                    let evidence = try result(input, id: "read-servings")
                    #expect(evidence.contains(#""kind": "signed", "value": 6"#))
                    #expect(evidence.contains(#""revision": 7"#))
                    return .text("Six servings")
                default: throw Failure.unexpectedExchange
                }
            }
            let assistant = SBJAssistant(host: host, configuration: .init(model: .provider(provider), communication: mode, knowledgeIntegration: .init(initialDisclosure: .discovery)))
            try await assistant.prepare()
            #expect(reads == 0)
            try await assistant.send("How many servings?")
            #expect(assistant.messages.last?.text == "Six servings")
            #expect(provider.configurations.first?.tools.map(\.name) == ["discover", "resolve", "read"])
            #expect(provider.configurations.first?.communication == mode)
            let events = assistant.audit().events
            let requests = events.filter { $0.kind == .actorRequest }
            #expect(requests.count == 2)
            for request in requests {
                #expect(events.contains { $0.kind == .actorResponse && $0.exchangeID == request.exchangeID })
                #expect(events.contains { $0.kind == .encodedEvidence && $0.exchangeID == request.exchangeID })
            }
        }
    }

    @Test func typeOnlyCannotExecuteRuntimeAndUncommunicatedIDsAreRejected() async throws {
        let id = try ordinal([.property("servings")])
        let provider = ControlledProvider(); provider.structuralToolsEnabled = true
        provider.responseScript = { _, exchange, input in
            switch exchange {
            case 1: return try call("read", "forbidden", ["declarationID": id, "projection": "value"])
            case 2:
                #expect(try result(input, id: "forbidden").contains("unsupportedOperation"))
                return try call("discover", "undisclosed", ["action": "inspect", "declarationID": id])
            case 3:
                #expect(try result(input, id: "undisclosed").contains("not communicated"))
                return .text("No runtime access")
            default: throw Failure.unexpectedExchange
            }
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .init(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery)))
        try await assistant.send("What are the servings?")
        #expect(provider.configurations.first?.tools.map(\.name) == ["discover"])
        #expect(assistant.audit().events.filter { $0.kind == .actorRequest }.isEmpty)
    }

    @Test func authorizedCalculationUsesExactMethodAndNoCommit() async throws {
        let provider = ControlledProvider(); provider.structuralToolsEnabled = true
        let sample = SBJStructureSampleModel()
        var commits = 0
        let host = SBJAIHost(read: { .init(id: "recipe", revision: 1, content: sample, isolation: .valueSemantic, allowsEditing: false) },
                             commit: { _, _ in commits += 1 }, authorizeMethod: { _, effect in effect == .calculation })
        let identifier = try #require(source.catalog.methods(at: []).first { $0.definition.sourceName == "projectedPreparationMinutes" }).definition.identifier
        let root = try ordinal([])
        provider.responseScript = { _, exchange, input in
            switch exchange {
            case 1: return try call("discover", "method", ["action": "inspect", "declarationID": root, "facets": ["operations", "nomenclature"]])
            case 2:
                #expect(try result(input, id: "method").contains(identifier.sourceName))
                return try call("calculate", "calc", ["declarationID": root, "sourceName": identifier.sourceName,
                    "parameterTypes": identifier.parameters.map(\.typeName), "parameterLabels": identifier.parameters.map { $0.label ?? "" },
                    "returnType": identifier.returnTypeName, "arguments": [["kind": "signed", "value": "3"], ["kind": "bool", "value": "false"]]])
            case 3:
                #expect(try result(input, id: "calc").contains(#""kind": "signed", "value": 60"#))
                return .text("60 minutes")
            default: throw Failure.unexpectedExchange
            }
        }
        let assistant = SBJAssistant(host: host, configuration: .init(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery)))
        try await assistant.send("How long for three batches?")
        #expect(provider.configurations.first?.tools.map(\.name) == ["discover", "resolve", "read", "calculate"])
        #expect(commits == 0)
        #expect(sample.servings == 4)
    }

    @Test func toolDecoderRejectsUnknownFieldsAndPreservesLiteralSelectors() throws {
        let id = try ordinal([.property("pantryByKey"), .member, .dictionaryValue])
        let decoder = SBJStructuralToolDecoder(source: source, references: [:], communicatedIDs: [id])
        let args = try JSONSerialization.data(withJSONObject: ["declarationID": id, "projection": "value", "members": [["stepIndex": 1, "kind": "dictionaryKey", "key": ["kind": "text", "value": "*"]]]])
        guard case .request(.read(let read)) = try decoder.decode(tool: .read, arguments: args),
              case .declaration(_, let selectors) = read.selection, selectors.count == 1,
              case .dictionaryKey(.text(let key)) = selectors[0].selector else { throw Failure.unexpectedExchange }
        #expect(key == "*")
        let invalid = try JSONSerialization.data(withJSONObject: ["declarationID": id, "projection": "value", "mutation": "replace"])
        #expect(throws: SBJSchemaFailure.self) { try decoder.decode(tool: .read, arguments: invalid) }
    }

    @Test func contextExhaustionReplacesSessionOnceAndPreservesCompletedHistory() async throws {
        let provider = ControlledProvider(); provider.structuralToolsEnabled = true
        provider.responseScript = { session, exchange, input in
            if session == 0 && exchange == 2 { throw SBJAIError.contextLimit }
            if session == 1 {
                #expect(input.messages.contains { if case .historicalTurn(let user, _) = $0 { return user == "First" }; return false })
                #expect(input.messages.contains { if case .context(let data) = $0 { return data.contains("Initial static schema") }; return false })
            }
            return .text("Answer")
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .init(model: .provider(provider)))
        try await assistant.send("First")
        try await assistant.send("Follow up")
        #expect(provider.sessions.count == 2)
        #expect(assistant.messages.count == 4)
        #expect(assistant.audit().events.contains { $0.kind == .lifecycle && $0.payload.contains("retrying once") })
    }
    @Test func historicalReferenceDiscoveryIsExplicitAndRevisionBoundInBothModes() async throws {
        let id = try ordinal([.property("servings")])
        for mode in [SBJAICommunication.autonomous, .guided] {
            let provider = ControlledProvider(); provider.structuralToolsEnabled = true
            let sample = SBJStructureSampleModel()
            let host = SBJAIHost(read: { .init(id: "recipe", revision: 1, content: sample, isolation: .valueSemantic, allowsEditing: false) })
            provider.responseScript = { _, exchange, input in
                switch exchange {
                case 1: return try call("discover", "find", ["action": "match", "components": ["servings"], "limit": 1])
                case 2: return try call("resolve", "resolved", ["declarationID": id, "limit": 1])
                case 3:
                    #expect(try result(input, id: "resolved").contains("referenceID"))
                    return try call("resolve", "history", ["history": true, "limit": 1])
                case 4:
                    let history = try result(input, id: "history")
                    #expect(history.contains("referenceHistory"))
                    #expect(history.contains("servings"))
                    #expect(history.contains("referenceID"))
                    return .text("Reference recovered")
                default: throw Failure.unexpectedExchange
                }
            }
            let assistant = SBJAssistant(host: host, configuration: .init(model: .provider(provider), communication: mode, knowledgeIntegration: .init(initialDisclosure: .discovery)))
            try await assistant.send("Discover a reference")
            #expect(assistant.messages.last?.text == "Reference recovered")
        }
    }

}
#endif
