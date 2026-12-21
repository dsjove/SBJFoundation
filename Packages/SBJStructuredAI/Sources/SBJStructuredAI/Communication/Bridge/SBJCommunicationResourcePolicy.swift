import Foundation

/// Token measurements are provider facts. Bytes are independent transport bounds.
struct SBJCommunicationResourcePolicy: Sendable {
    let capacity: Int?
    let promptTokens: Int?
    let automaticVocabularyReserveTokens: Int
    let responseReserve: Int
    let limits: SBJAIResourceLimits

    init(
        capacity: Int?,
        promptTokens: Int?,
        configuration: SBJAIConfiguration
    ) {
        self.capacity = capacity
        self.promptTokens = promptTokens
        automaticVocabularyReserveTokens = configuration.automaticVocabularyReserveTokens
        responseReserve = configuration.responseReserveTokens
        limits = configuration.resourceLimits
    }

    /// Nil means no reliable budget or that measured costs exceed it.
    private func remaining(_ costs: [Int]) -> Int? {
        guard let capacity, capacity > 0 else { return nil }
        var available = capacity
        for cost in costs {
            guard cost >= 0, cost <= available else { return nil }
            available -= cost
        }
        return available
    }

    func initialReserve(automatic: Bool, schema: SBJAIInitialSchema?) -> Int {
        guard automatic, schema != .discovery else { return responseReserve }
        // A vocabulary is compact, not structural evidence. Leave space for
        // a discovery exchange as well as the final response, instead of
        // reserving half the window before any conversation has begun.
        if schema == .dataDefinition {
            return max(responseReserve, automaticVocabularyReserveTokens)
        }
        return max(responseReserve, limits.automaticStructuralReserveTokens)
    }

    func fitsInitial(overhead: Int?, initialContextBytes: Int, automatic: Bool, schema: SBJAIInitialSchema?) -> Bool {
        if capacity != nil, let overhead, let promptTokens {
            return remaining([overhead, promptTokens, initialReserve(automatic: automatic, schema: schema)]) != nil
        }
        return !automatic || schema == .discovery || initialContextBytes <= limits.maximumUnmeasuredInitialContextBytes
    }

    func shouldReplace(occupied: Int?, exchanges: Int) -> Bool {
        if let occupied, let promptTokens, capacity != nil, occupied >= 0 {
            return remaining([occupied, promptTokens, responseReserve]) == nil
        }
        return exchanges >= limits.maximumUnmeasuredExchanges
    }

    func evidenceTokens(overhead: Int?, occupied: Int?) -> Int? {
        guard capacity != nil, let base = occupied ?? overhead, let promptTokens else { return nil }
        return remaining([max(base, overhead ?? 0), promptTokens, responseReserve]) ?? 0
    }

    func historyBudget(overhead: Int?) -> Int? {
        guard capacity != nil, let overhead, let promptTokens else { return nil }
        return remaining([overhead, promptTokens, responseReserve, limits.historyEvidenceReserveTokens]) ?? 0
    }
}
