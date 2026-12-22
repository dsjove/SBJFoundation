import SBJStructuredSemantics
@testable import SBJStructuredAI

// Test-owned policies: do not derive these values from the public initializers'
// defaults. Tests can override one dimension without inheriting unrelated
// changes to application configuration.
extension SBJAIResourceLimits {
	static func testFixture(
		maximumUnmeasuredInitialContextBytes: Int = 2_048,
		automaticStructuralReserveTokens: Int = 2_048,
		historyEvidenceReserveTokens: Int = 512,
		maximumToolCalls: Int = 16,
		maximumArgumentBytes: Int = 16_384,
		maximumUnmeasuredExchanges: Int = 12,
		maximumResponseTokens: Int = 768,
		turnTimeoutSeconds: Int = 120,
		maximumGuidedCorrectionAttempts: Int = 2
	) -> Self {
		.init(
			maximumStaticEncodingBytes: 131_072,
			maximumUnmeasuredInitialContextBytes: maximumUnmeasuredInitialContextBytes,
			automaticStructuralReserveTokens: automaticStructuralReserveTokens,
			historyEvidenceReserveTokens: historyEvidenceReserveTokens,
			maximumSupplementaryNomenclatureTokens: 128,
			maximumEvidenceBytes: 12_288,
			maximumTurnEvidenceBytes: 32_768,
			maximumToolCalls: maximumToolCalls,
			maximumArgumentBytes: maximumArgumentBytes,
			maximumTurnArgumentBytes: 32_768,
			maximumUnmeasuredExchanges: maximumUnmeasuredExchanges,
			maximumHistoryBytes: 8_192,
			maximumHistoryTurns: 8,
			maximumRepeatedExchanges: 2,
			turnTimeoutSeconds: turnTimeoutSeconds,
			maximumResponseTokens: maximumResponseTokens,
			maximumGuidedCorrectionAttempts: maximumGuidedCorrectionAttempts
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
		communication: SBJAICommunication = .autonomous,
		streamsResponses: Bool = false,
		knowledgeIntegration: SBJAIKnowledgeIntegration = .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: true))),
		domainInstructions: String = "",
		enablesNaturalConversation: Bool = true,
		verbosity: SBJAIVerbosity = .concise,
		includesInstructionExamples: Bool = false,
		toolingStrategy: SBJAIToolingStrategy = .consolidated,
		toolScope: SBJAIToolScope = .resolution,
		automaticVocabularyReserveTokens: Int = 384,
		responseReserveTokens: Int = 128,
		resourceLimits: SBJAIResourceLimits = .testFixture()
	) -> Self {
		.init(
			model: model,
			isEnabled: isEnabled,
			communication: communication,
			streamsResponses: streamsResponses,
			knowledgeIntegration: knowledgeIntegration,
			encoding: .yaml(anchors: false),
			domainInstructions: domainInstructions,
			enablesNaturalConversation: enablesNaturalConversation,
			verbosity: verbosity,
			includesInstructionExamples: includesInstructionExamples,
			toolingStrategy: toolingStrategy,
			toolScope: toolScope,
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
