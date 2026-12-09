/// Frozen semantic input and provider-independent result budget for one session.
struct SBJAIToolContext: Sendable {
    let snapshot: SBJSemanticReadSnapshot
    let semanticMatching: any SBJAISemanticMatchingStrategy
    let isCurrent: @MainActor @Sendable () -> Bool
    let structuralEncoding: any SBJStructuralEncoding
    let trace: SBJAIToolTrace
    let tokenCount: @Sendable (String) async throws -> Int?
    let contextCapacity: @Sendable () async throws -> Int?
}
