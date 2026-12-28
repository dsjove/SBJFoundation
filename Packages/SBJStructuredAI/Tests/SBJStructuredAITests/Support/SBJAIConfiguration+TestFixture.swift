import SBJStructuredSemantics
import SBJStructure
@testable import SBJStructuredAI

// Test-owned policies: do not derive these values from the public initializers'
// defaults. Tests can override one dimension without inheriting unrelated
// changes to application configuration.
extension SBJAIResourceLimits {
	static func testFixture(
		maximumUnmeasuredInitialContextBytes: Int = 2_048,
		automaticStructuralReserveTokens: Int = 2_048,
		maximumToolCalls: Int = 16,
		maximumArgumentBytes: Int = 16_384,
		maximumEvidenceBytes: Int = 12_288,
		maximumUnmeasuredExchanges: Int = 12,
		maximumResponseTokens: Int = 768,
		turnTimeoutSeconds: Int = 120
	) -> Self {
		.init(
			maximumStaticEncodingBytes: 131_072,
			maximumUnmeasuredInitialContextBytes: maximumUnmeasuredInitialContextBytes,
			automaticStructuralReserveTokens: automaticStructuralReserveTokens,
			maximumEvidenceBytes: maximumEvidenceBytes,
			maximumTurnEvidenceBytes: 32_768,
			maximumToolCalls: maximumToolCalls,
			maximumArgumentBytes: maximumArgumentBytes,
			maximumTurnArgumentBytes: 32_768,
			maximumUnmeasuredExchanges: maximumUnmeasuredExchanges,
			maximumHistoryBytes: 8_192,
			maximumHistoryTurns: 8,
			maximumRepeatedExchanges: 2,
			turnTimeoutSeconds: turnTimeoutSeconds,
			maximumResponseTokens: maximumResponseTokens
		)
	}
}

extension SBJDataDefinitionOptions {
	static func testVocabulary(aliases: Bool) -> Self {
		.init(
			aliases: aliases,
			summary: false,
			description: false,
			structural: false,
			enumValues: false
		)
	}
}

extension SBJAIConfiguration {
	static func testFixture(
		model: SBJLanguageModel = .none,
		isEnabled: Bool = true,
		streamsResponses: Bool = false,
		recordsToolMetadata: Bool = false,
		knowledgeIntegration: SBJAIKnowledgeIntegration = .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: true))),
		domainInstructions: String = "",
		enablesNaturalConversation: Bool = true,
		verbosity: SBJAIVerbosity = .concise,
		toolScope: SBJAIToolScope = .resolution,
		traversalOrder: SBJTraversalOrder = .ownershipFirst,
		automaticVocabularyReserveTokens: Int = 384,
		responseReserveTokens: Int = 128,
		resourceLimits: SBJAIResourceLimits = .testFixture()
	) -> Self {
		.init(
			model: model,
			isEnabled: isEnabled,
			streamsResponses: streamsResponses,
			recordsToolMetadata: recordsToolMetadata,
			knowledgeIntegration: knowledgeIntegration,
			domainInstructions: domainInstructions,
			enablesNaturalConversation: enablesNaturalConversation,
			verbosity: verbosity,
			toolScope: toolScope,
			traversalOrder: traversalOrder,
			automaticVocabularyReserveTokens: automaticVocabularyReserveTokens,
			responseReserveTokens: responseReserveTokens,
			resourceLimits: resourceLimits
		)
	}
}

extension SBJAssistantViewOptions {
	static func testFixture(hasFeedbackDialog: Bool = true, hasMicrophoneToggle: Bool = true) -> Self {
		.init(
			hasSpeechToggle: true,
			hasMicrophoneToggle: hasMicrophoneToggle,
			hasDiagnostics: true,
			hasShareDialog: true,
			hasFeedbackDialog: hasFeedbackDialog,
			simpleCommands: true,
			hasResetButton: true,
			allowsTextInput: true,
			hasSearch: false
		)
	}
}
