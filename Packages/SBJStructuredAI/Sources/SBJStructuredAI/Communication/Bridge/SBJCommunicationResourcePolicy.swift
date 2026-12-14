import Foundation

/// Token measurements are provider facts. Bytes are independent transport bounds.
struct SBJCommunicationResourcePolicy: Sendable {
    let capacity: Int?
    let promptTokens: Int?
    var responseReserve: Int { capacity.map { min(768, max(256, $0 / 5)) } ?? 512 }
    var dialogueReserve: Int { capacity.map { max(responseReserve, $0 / 2) } ?? 0 }
    var maximumEvidenceBytes: Int { 12_288 }
    var maximumTurnEvidenceBytes: Int { 32_768 }
    var maximumToolCalls: Int { 16 }
    var maximumArgumentBytes: Int { 16_384 }
    var maximumTurnArgumentBytes: Int { 32_768 }
    var maximumUnmeasuredExchanges: Int { 12 }
    var maximumHistoryBytes: Int { 8_192 }
    var maximumHistoryTurns: Int { 8 }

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

    func fitsInitial(overhead: Int?, initialContextBytes: Int, automatic: Bool, discovery: Bool) -> Bool {
        if capacity != nil, let overhead, let promptTokens {
            let reserve = automatic && !discovery ? dialogueReserve : responseReserve
            return remaining([overhead, promptTokens, reserve]) != nil
        }
        return !automatic || discovery || initialContextBytes <= 2_048
    }

    func shouldReplace(occupied: Int?, exchanges: Int) -> Bool {
        if let occupied, let promptTokens, capacity != nil, occupied >= 0 {
            return remaining([occupied, promptTokens, responseReserve]) == nil
        }
        return exchanges >= maximumUnmeasuredExchanges
    }

    func evidenceTokens(overhead: Int?, occupied: Int?) -> Int? {
        guard capacity != nil, let base = occupied ?? overhead, let promptTokens else { return nil }
        return remaining([max(base, overhead ?? 0), promptTokens, responseReserve]) ?? 0
    }

    func historyBudget(overhead: Int?) -> Int? {
        guard let capacity, let overhead, let promptTokens else { return nil }
        return remaining([overhead, promptTokens, responseReserve, min(512, capacity / 8)]) ?? 0
    }
}
