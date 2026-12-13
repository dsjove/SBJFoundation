import Foundation

/// Search is read-only and subject to the same snapshot and result-size policy
/// as the other tools. Compact JSON is a tool contract, not a schema strategy.
/// Architecture: Semantic concepts are opaque input to an AI retrieval service.
/// No lexical fallback or expression-based member extraction.
struct SBJAISemanticSearchExecutor: Sendable {
    let context: SBJAIToolContext

    @concurrent
    func execute(_ query: String) async throws -> String {
        try Task.checkCancellation()
        let encoding = context.structuralEncoding
        guard await context.isCurrent() else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, query.utf8.count <= 2048 else {
            return encoding.encodeReadResult(.error("Supply a nonempty, specific field concept (at most 2048 UTF-8 bytes)."))
        }
        do {
            let addresses: [SBJAISemanticIndex.Address]
            if context.semanticMatching is SBJAINoSemanticMatching { addresses = [] }
            else {
                let members = try await SBJAIRuntimeMemberIndex.build(snapshot: context.snapshot)
                addresses = try await members.retrievalAddresses(index: context.snapshot.semanticIndex, strategy: context.semanticMatching)
            }
            let result = try await context.snapshot.semanticIndex.search(query, limit: 5, strategy: context.semanticMatching, addresses: addresses)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            let capacity: Int?
            do { capacity = try await context.contextCapacity() }
            catch is CancellationError { throw CancellationError() }
            catch { capacity = nil }
            // Remove lowest ranked candidates before exceeding the budget.
            for count in stride(from: result.candidates.count, through: result.candidates.isEmpty ? 0 : 1, by: -1) {
                try Task.checkCancellation()
                guard await context.isCurrent() else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                let bounded = SBJAISemanticIndex.Result(strategy: result.strategy, candidates: Array(result.candidates.prefix(count)))
                let text = String(decoding: try encoder.encode(bounded), as: UTF8.self)
                // Hard byte cap also protects providers that cannot count tokens.
                guard text.utf8.count <= 4096 else { continue }
                if let capacity {
                    let tokens: Int?
                    do { tokens = try await context.tokenCount(text) }
                    catch is CancellationError { throw CancellationError() }
                    catch { tokens = nil }
                    if let tokens, tokens > max(1, capacity / 10) { continue }
                }
                try Task.checkCancellation()
                guard await context.isCurrent() else { return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                return text
            }
            return encoding.encodeReadResult(.error(SBJAINativeToolGuidance.resultTooLarge))
        } catch is CancellationError { throw CancellationError() }
        catch { return encoding.encodeReadResult(.error("Semantic retrieval unavailable. Use structural discovery. \(error.localizedDescription)")) }
    }
}
