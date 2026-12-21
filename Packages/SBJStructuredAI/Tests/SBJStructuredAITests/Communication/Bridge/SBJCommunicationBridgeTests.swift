import SBJStructuredSemantics
import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Communication resources")
struct SBJCommunicationResourceTests {
    @Test func automaticDisclosureReservesDialogueAndUnknownCountsRemainUnknown() {
        let measured = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 100, configuration: .testFixture(responseReserveTokens: 768))
        #expect(measured.fitsInitial(overhead: 1800, initialContextBytes: 900, automatic: true, schema: .catalog))
        #expect(!measured.fitsInitial(overhead: 2200, initialContextBytes: 900, automatic: true, schema: .catalog))
        #expect(measured.fitsInitial(overhead: 2200, initialContextBytes: 900, automatic: false, schema: nil))
        #expect(measured.evidenceTokens(overhead: 1800, occupied: 2500) == 728)
        let unknown = SBJCommunicationResourcePolicy(capacity: nil, promptTokens: nil, configuration: .testFixture())
        #expect(unknown.evidenceTokens(overhead: nil, occupied: nil) == nil)
        #expect(!unknown.fitsInitial(overhead: nil, initialContextBytes: 4096, automatic: true, schema: .catalog))
        #expect(unknown.fitsInitial(overhead: nil, initialContextBytes: 4096, automatic: false, schema: nil))
    }
    @Test func initialDisclosureIsAConfigurationDefaultNotAFrameworkRequirement() {
        let defaults = SBJAIConfiguration().knowledgeIntegration
        #expect(defaults.schema == .dataDefinition)
        let discovery = SBJAIConfiguration.testFixture(knowledgeIntegration: .init(initialDisclosure: .discovery)).knowledgeIntegration
        #expect(discovery.vocabularyOptions == nil)
        #expect(SBJKnowledgeIntegrationStrategy(configuration: discovery).candidates(recovering: false) == [.discovery])
        let preferred = SBJAIConfiguration.testFixture(knowledgeIntegration: .init(initialDisclosure: .vocabularyPreferred(options: .testVocabulary(aliases: true)))).knowledgeIntegration
        #expect(SBJKnowledgeIntegrationStrategy(configuration: preferred).candidates(recovering: false) == [.dataDefinition, .discovery])
    }

    @Test func configurableVocabularyAdmissionAndResponseReserves() {
        let baseline = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 6, configuration: .testFixture(automaticVocabularyReserveTokens: 1152, responseReserveTokens: 768))
        #expect(baseline.initialReserve(automatic: true, schema: .dataDefinition) == 1152)
        #expect(!baseline.fitsInitial(overhead: 3678, initialContextBytes: 1, automatic: true, schema: .dataDefinition))

        let configuration = SBJAIConfiguration.testFixture()
        let adjusted = SBJCommunicationResourcePolicy(
            capacity: 4096,
            promptTokens: 6,
            configuration: configuration
        )
        #expect(adjusted.initialReserve(automatic: true, schema: .dataDefinition) == 384)
        #expect(adjusted.fitsInitial(overhead: 3678, initialContextBytes: 1, automatic: true, schema: .dataDefinition))
        #expect(!adjusted.fitsInitial(overhead: 3707, initialContextBytes: 1, automatic: true, schema: .dataDefinition))
        #expect(adjusted.initialReserve(automatic: false, schema: .dataDefinition) == 128)
        #expect(adjusted.initialReserve(automatic: true, schema: .discovery) == 128)
        #expect(adjusted.evidenceTokens(overhead: 3678, occupied: nil) == 284)
        #expect(!adjusted.shouldReplace(occupied: 3678, exchanges: 0))

        let floor = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 6, configuration: .testFixture(automaticVocabularyReserveTokens: 0, responseReserveTokens: 768))
        #expect(floor.initialReserve(automatic: true, schema: .dataDefinition) == 768)
        let normalized = SBJAIConfiguration.testFixture(automaticVocabularyReserveTokens: -1, responseReserveTokens: -1)
        #expect(normalized.automaticVocabularyReserveTokens == 0)
        #expect(normalized.responseReserveTokens == 0)
        let extreme = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 6, configuration: .testFixture(responseReserveTokens: Int.max))
        #expect(extreme.initialReserve(automatic: true, schema: .dataDefinition) == Int.max)
    }

    @Test func configuredLimitsControlAdmissionHistoryAndRollover() {
        let configuration = SBJAIConfiguration.testFixture(
            responseReserveTokens: 100,
            resourceLimits: .testFixture(
                maximumUnmeasuredInitialContextBytes: 30,
                automaticStructuralReserveTokens: 800,
                historyEvidenceReserveTokens: 200,
                maximumUnmeasuredExchanges: 3
            )
        )
        let unknown = SBJCommunicationResourcePolicy(capacity: nil, promptTokens: nil, configuration: configuration)
        #expect(unknown.fitsInitial(overhead: nil, initialContextBytes: 30, automatic: true, schema: .dataDefinition))
        #expect(!unknown.fitsInitial(overhead: nil, initialContextBytes: 31, automatic: true, schema: .dataDefinition))
        #expect(!unknown.shouldReplace(occupied: nil, exchanges: 2))
        #expect(unknown.shouldReplace(occupied: nil, exchanges: 3))
        let measured = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 20, configuration: configuration)
        #expect(measured.initialReserve(automatic: true, schema: .catalog) == 800)
        #expect(measured.historyBudget(overhead: 3000) == 776)
    }

    @Test func resourceCostsCannotOverflowOrFabricateKnownCapacity() {
        let measured = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: Int.max, configuration: .testFixture())
        #expect(!measured.fitsInitial(overhead: Int.max, initialContextBytes: 1, automatic: false, schema: nil))
        #expect(measured.evidenceTokens(overhead: Int.max, occupied: Int.max) == 0)
        #expect(measured.historyBudget(overhead: Int.max) == 0)
        #expect(measured.shouldReplace(occupied: Int.max, exchanges: 0))
        let unknown = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: nil, configuration: .testFixture())
        #expect(!unknown.shouldReplace(occupied: nil, exchanges: 11))
        #expect(unknown.shouldReplace(occupied: nil, exchanges: 12))
    }
}

#if DEBUG
import SBJStructure

@Suite("Integrated structural communication") @MainActor
struct SBJCommunicationBridgeTests {
    @Test func examplesAreOptionalWithoutChangingRegisteredCapabilities() async throws {
        for mode in [SBJAICommunication.autonomous, .guided] {
            let provider = ControlledProvider()
            provider.structuralToolsEnabled = true
            for enabled in [false, true] {
                let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(model: .provider(provider), communication: mode, knowledgeIntegration: .init(initialDisclosure: .discovery), includesInstructionExamples: enabled))
                try await assistant.send("Hello")
            }
            let without = try #require(provider.configurations.first)
            let with = try #require(provider.configurations.last)
            #expect(without.tools == with.tools)
            #expect(without.communication == mode)
            #expect(with.communication == mode)
            #expect(!without.instructions.contains("Illustration:"))
            #expect(with.instructions.contains("Illustration:"))

        }
    }

	@Test func streamingPolicyDoesNotChangeStructuralRegistration() async throws {
		for mode in [SBJAICommunication.autonomous, .guided] {
			let provider = ControlledProvider()
			provider.structuralToolsEnabled = true
			provider.measuredRegistrationTokens = 900
			provider.measuredTextTokens = 20
			for streams in [true, false] {
				let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
					model: .provider(provider), communication: mode, streamsResponses: streams))
				try await assistant.send("Resolve Servings")
				#expect(assistant.audit().events.contains { $0.payload.contains("Streams responses: \(streams)") })
			}
			let streaming = try #require(provider.configurations.first)
			let complete = try #require(provider.configurations.last)
			#expect(streaming.streamsResponses && !complete.streamsResponses)
			#expect(!streaming.tools.isEmpty)
			#expect(streaming.tools == complete.tools)
			#expect(streaming.instructions == complete.instructions)
		}
	}

	@Test func naturalConversationPolicyDoesNotChangeStructuralRegistration() async throws {
		for mode in [SBJAICommunication.autonomous, .guided] {
			let provider = ControlledProvider()
			provider.structuralToolsEnabled = true
			provider.measuredRegistrationTokens = 900
			provider.measuredTextTokens = 20
			for enabled in [true, false] {
				let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
					model: .provider(provider), communication: mode, enablesNaturalConversation: enabled))
				try await assistant.send("Hello")
			}
			let natural = try #require(provider.configurations.first)
			let restricted = try #require(provider.configurations.last)
			#expect(!natural.tools.isEmpty)
			#expect(natural.tools == restricted.tools)
			#expect(natural.instructions.contains("general conversation without tools"))
			#expect(restricted.instructions.contains("Focus on application-related requests"))
			#expect(!restricted.instructions.contains("general conversation without tools"))
			for registration in [natural, restricted] {
				#expect(registration.instructions.contains("Finishing ingredient:"))
				#expect(registration.instructions.contains("Call tools only when"))
				#expect(registration.instructions.contains("clarify ambiguous intent"))
			}
		}
	}

    @Test(arguments: [true, false])
    func dataDefinitionIsStaticInstructionVocabularyAndDoesNotCommunicateAddresses(aliases: Bool) async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 900
        provider.measuredTextTokens = 20
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .testFixture(model: .provider(provider), communication: .autonomous, knowledgeIntegration: .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: aliases)))))
        try await assistant.send("Hello")
        let configuration = try #require(provider.configurations.first)
        #expect(configuration.tools.map(\.name) == ["resolve", "describe"])
        #expect(configuration.instructions.contains("Finishing ingredient:"))
        #expect(configuration.instructions.contains("Finishing ingredient: [Garnish, Topping]") == aliases)
        #expect(configuration.instructions.contains("DataDefinition provides primary names and aliases.") == aliases)
        #expect(!configuration.instructions.contains("stock-001"))
        let session = try #require(provider.sessions.first)
        let input = try #require(session.inputs.first)
        #expect(input.messages.count == 1)
        #expect(!configuration.instructions.contains("Root declaration ID"))

    }

    @Test func rejectedExplicitDataDefinitionRetainsPreparationAuditWithoutRetry() async throws {
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 4000
        provider.measuredTextTokens = 20
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
            configuration: .testFixture(model: .provider(provider), communication: .autonomous, knowledgeIntegration: .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: true))), responseReserveTokens: 768))
        await #expect(throws: SBJAIError.contextLimit) { try await assistant.send("Hello") }
        let events = assistant.audit().events
        let vocabulary = try #require(events.firstIndex { $0.payload.contains("dataDefinitionInstruction:\n") })
        let rejection = try #require(events.firstIndex { $0.payload.hasPrefix("Initial registration budget rejected") })
        #expect(vocabulary < rejection)
        let measurements = events.filter { $0.kind == .resourceMeasurement }
        #expect(measurements.count == 1)
        #expect(measurements.contains { $0.payload.contains("Model resources:\n") && $0.payload.contains("userPromptTokens: 20") })
        #expect(measurements.contains { $0.payload.contains("Initial budget:\n") && $0.payload.contains("initialTotalRequiredTokens: 4788") })
        #expect(measurements.first?.payload.hasPrefix("Resource statistics:") == true)
        #expect(measurements.first?.payload.contains("initialBudgetHeadroomTokens: -692") == true)
        #expect(measurements.first?.payload.contains("UTF8Bytes:") == false)
        #expect(events[vocabulary].payload.contains("Finishing ingredient:"))
        #expect(!events[vocabulary].payload.contains("stock-001"))
        #expect(events.contains { $0.payload.contains("combinedRegistrationTokens: 4000") })
        #expect(events.contains { $0.payload.contains("registrationAndInitialSchemaTokens: 4000") })
        #expect(events.contains { $0.payload.contains("dataDefinitionTokens: 20") })
        #expect(events.contains { $0.payload.contains("reservedResponseTokens: 768") })
        #expect(events.contains { $0.payload.contains("availableContextTokens: 0") })
        let requested = try #require(events.first { $0.payload.hasPrefix("Requested configuration:") })
        #expect(requested.payload.contains("Instruction revision: \(SBJPathCommunicationInstructions.revision)"))
        #expect(requested.payload.contains("Tooling revision: \(SBJPathTool.revision)"))
        #expect(requested.payload.contains("Audit reporting revision: \(SBJAIAudit.reportingRevision)"))
        let prepared = try #require(events.first { $0.payload.hasPrefix("Prepared registration candidate") })
        #expect(prepared.id == events[vocabulary].id)
        #expect(events.filter { $0.payload.contains("Finishing ingredient:") }.count == 1)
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
            configuration: .testFixture(model: .provider(provider), communication: .autonomous, knowledgeIntegration: .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: true)))))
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
            configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .vocabularyPreferred(options: .testVocabulary(aliases: true))), automaticVocabularyReserveTokens: 1152, responseReserveTokens: 768))
        try await assistant.send("Hello")
        let events = assistant.audit().events
        #expect(events.contains { $0.payload.contains("dataDefinitionInstruction:\n") })
        #expect(events.contains { $0.payload.hasPrefix("Initial registration budget rejected") })
        #expect(events.contains { $0.payload.contains("Requested schema: automatic; effective: discovery") })
        #expect(provider.registrationMeasurements == 2)
        #expect(events.filter { $0.payload.hasPrefix("Prepared registration candidate") }.count == 2)
        #expect(events.contains { $0.payload.contains("Shared sections (candidate→baseline)") })
        #expect(events.filter { $0.payload.contains("Finishing ingredient:") }.count == 1)
        #expect(provider.sessions.count == 1)
    }






    @Test func contextExhaustionReplacesSessionOnceAndPreservesCompletedHistory() async throws {
        let provider = ControlledProvider(); provider.structuralToolsEnabled = true
        provider.responseScript = { session, exchange, input in
            if session == 0 && exchange == 2 { throw SBJAIError.contextLimit }
            if session == 1 {
                #expect(input.messages.contains { if case .historicalTurn(let user, _) = $0 { return user == "First" }; return false })
            }
            return .text("Answer")
        }
        let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .vocabularyPreferred(options: .testVocabulary(aliases: true)))))
        try await assistant.send("First")
        try await assistant.send("Follow up")
        #expect(provider.sessions.count == 2)
        #expect(assistant.messages.count == 4)
        #expect(assistant.audit().events.contains { $0.kind == .lifecycle && $0.payload.contains("retrying once") })
    }

}
#endif
