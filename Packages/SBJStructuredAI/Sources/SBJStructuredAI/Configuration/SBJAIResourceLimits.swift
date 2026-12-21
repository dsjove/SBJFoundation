import Foundation

/// Communication bounds, independent of the provider's measured context capacity.
public struct SBJAIResourceLimits: Sendable, Equatable {
	public let maximumStaticEncodingBytes: Int
	public let maximumUnmeasuredInitialContextBytes: Int
	public let automaticStructuralReserveTokens: Int
	public let historyEvidenceReserveTokens: Int
	public let maximumSupplementaryNomenclatureTokens: Int
	public let maximumEvidenceBytes: Int
	public let maximumTurnEvidenceBytes: Int
	public let maximumToolCalls: Int
	public let maximumArgumentBytes: Int
	public let maximumTurnArgumentBytes: Int
	public let maximumUnmeasuredExchanges: Int
	public let maximumHistoryBytes: Int
	public let maximumHistoryTurns: Int
	public let maximumRepeatedExchanges: Int
	public let turnTimeoutSeconds: Int
	public let maximumResponseTokens: Int
	public let maximumGuidedCorrectionAttempts: Int

	public init(
		maximumStaticEncodingBytes: Int = 131_072,
		maximumUnmeasuredInitialContextBytes: Int = 2_048,
		automaticStructuralReserveTokens: Int = 2_048,
		historyEvidenceReserveTokens: Int = 512,
		maximumSupplementaryNomenclatureTokens: Int = 128,
		maximumEvidenceBytes: Int = 12_288,
		maximumTurnEvidenceBytes: Int = 32_768,
		maximumToolCalls: Int = 16,
		maximumArgumentBytes: Int = 16_384,
		maximumTurnArgumentBytes: Int = 32_768,
		maximumUnmeasuredExchanges: Int = 12,
		maximumHistoryBytes: Int = 8_192,
		maximumHistoryTurns: Int = 8,
		maximumRepeatedExchanges: Int = 2,
		turnTimeoutSeconds: Int = 120,
		maximumResponseTokens: Int = 768,
		maximumGuidedCorrectionAttempts: Int = 2
	) {
		self.maximumStaticEncodingBytes = max(1, maximumStaticEncodingBytes)
		self.maximumUnmeasuredInitialContextBytes = max(0, maximumUnmeasuredInitialContextBytes)
		self.automaticStructuralReserveTokens = max(0, automaticStructuralReserveTokens)
		self.historyEvidenceReserveTokens = max(0, historyEvidenceReserveTokens)
		self.maximumSupplementaryNomenclatureTokens = max(0, maximumSupplementaryNomenclatureTokens)
		self.maximumEvidenceBytes = max(1, maximumEvidenceBytes)
		self.maximumTurnEvidenceBytes = max(0, maximumTurnEvidenceBytes)
		self.maximumToolCalls = max(0, maximumToolCalls)
		self.maximumArgumentBytes = max(0, maximumArgumentBytes)
		self.maximumTurnArgumentBytes = max(0, maximumTurnArgumentBytes)
		self.maximumUnmeasuredExchanges = max(1, maximumUnmeasuredExchanges)
		self.maximumHistoryBytes = max(0, maximumHistoryBytes)
		self.maximumHistoryTurns = max(0, maximumHistoryTurns)
		self.maximumRepeatedExchanges = max(1, maximumRepeatedExchanges)
		self.turnTimeoutSeconds = max(1, turnTimeoutSeconds)
		self.maximumResponseTokens = max(1, maximumResponseTokens)
		self.maximumGuidedCorrectionAttempts = max(0, maximumGuidedCorrectionAttempts)
	}
}
