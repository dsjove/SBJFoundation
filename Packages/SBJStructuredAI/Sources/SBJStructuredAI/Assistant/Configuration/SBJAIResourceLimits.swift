import Foundation

/// Communication bounds, independent of the provider's measured context capacity.
struct SBJAIResourceLimits: Sendable, Equatable, CustomStringConvertible {
	let maximumStaticEncodingBytes: Int
	let maximumUnmeasuredInitialContextBytes: Int
	let automaticStructuralReserveTokens: Int
	let maximumEvidenceBytes: Int
	let maximumTurnEvidenceBytes: Int
	let maximumToolCalls: Int
	let maximumArgumentBytes: Int
	let maximumTurnArgumentBytes: Int
	let maximumUnmeasuredExchanges: Int
	let maximumHistoryBytes: Int
	let maximumHistoryTurns: Int
	let maximumRepeatedExchanges: Int
	let turnTimeoutSeconds: Int
	let maximumResponseTokens: Int

	init(
		maximumStaticEncodingBytes: Int = 131_072,
		maximumUnmeasuredInitialContextBytes: Int = 2_048,
		automaticStructuralReserveTokens: Int = 2_048,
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
		maximumResponseTokens: Int = 768
	) {
		self.maximumStaticEncodingBytes = max(1, maximumStaticEncodingBytes)
		self.maximumUnmeasuredInitialContextBytes = max(0, maximumUnmeasuredInitialContextBytes)
		self.automaticStructuralReserveTokens = max(0, automaticStructuralReserveTokens)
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
	}
}

extension SBJAIResourceLimits {
	var description: String {
		[
			"maximumStaticEncodingBytes: \(maximumStaticEncodingBytes)",
			"maximumUnmeasuredInitialContextBytes: \(maximumUnmeasuredInitialContextBytes)",
			"automaticStructuralReserveTokens: \(automaticStructuralReserveTokens)",
			"maximumEvidenceBytes: \(maximumEvidenceBytes)",
			"maximumTurnEvidenceBytes: \(maximumTurnEvidenceBytes)",
			"maximumToolCalls: \(maximumToolCalls)",
			"maximumArgumentBytes: \(maximumArgumentBytes)",
			"maximumTurnArgumentBytes: \(maximumTurnArgumentBytes)",
			"maximumUnmeasuredExchanges: \(maximumUnmeasuredExchanges)",
			"maximumHistoryBytes: \(maximumHistoryBytes)",
			"maximumHistoryTurns: \(maximumHistoryTurns)",
			"maximumRepeatedExchanges: \(maximumRepeatedExchanges)",
			"turnTimeoutSeconds: \(turnTimeoutSeconds)",
			"maximumResponseTokens: \(maximumResponseTokens)"
		].joined(separator: "\n")
	}
}
