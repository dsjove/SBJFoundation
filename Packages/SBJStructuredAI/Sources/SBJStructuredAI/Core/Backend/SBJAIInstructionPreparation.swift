import Foundation

/// Selects an instruction representation within the provider's context budget.
/// Architecture: Bridge resource boundary: choose coherent structural projections
/// and encoding according to explicit requests and measured capacity. Preserve
/// discoverability; do not decide relevance from handcrafted interpretation of
/// the expression.
@MainActor
struct SBJAIInstructionPreparation<Root> {
    let contextProvider: SBJAIContext<Root>
    let evaluationContextMode: SBJAIEvaluationContextMode
    private var backend: any SBJAIBackend { contextProvider.backend }
    private var domainInstructions: String { contextProvider.configuration.domainInstructions }
    private var structuralEncoding: any SBJStructuralEncoding { contextProvider.configuration.structure.encoding }

    /// Measure the complete schema before prewarming. Never silently truncate it.
    func prepare(_ context: SBJSemanticReadSnapshot, tools: any SBJAISessionTools) async throws -> (text: String, diagnostics: [String]) {
        let composition = contextProvider.instructions()
        let full = composition.complete(snapshot: context)
        let toolTokens = try await sbjAIOptionalMetric { try await tools.tokenCount() }
        let fullTokens = try await sbjAIOptionalMetric { try await backend.instructionTokenCount(for: full) }
        let capacity = try await sbjAIOptionalMetric { try await backend.contextCapacity() }
        let baseTokens = try await sbjAIOptionalMetric { try await backend.instructionTokenCount(for: composition.base) }
        let appTokens = try await sbjAIOptionalMetric { try await backend.instructionTokenCount(for: domainInstructions) }
        let packageTokens = try await sbjAIOptionalMetric { try await backend.instructionTokenCount(for: composition.package) }
        let structure = structuralEncoding.encodeKeyPaths(context)
        let structureTokens = try await sbjAIOptionalMetric { try await backend.instructionTokenCount(for: structure) }
        var diagnostics = [
            "Static declarations: \(context.declarationCount)",
            "Expanded key paths: \(context.schemaEntries().count)",
            "Snapshot nodes: \(context.entries.count)",
            "Selected model: \(backend.providerName)",
            "Configured tools: \(tools.descriptors.map(\.name).joined(separator: ", "))"
        ]
        diagnostics += backend.capabilityDiagnostics
        for (index, tool) in tools.descriptors.enumerated() {
            let count = try await sbjAIOptionalMetric { try await tools.tokenCount(at: index) }
            diagnostics.append("Registered tool: \(tool.name)\nDescription: \(tool.description)\nIncludes schema in instructions: \(tool.includesSchemaInInstructions)\nStandalone token estimate: \(count.map { "\($0) tokens" } ?? "not reported")")
        }
        for (label, value) in [("Model context capacity", capacity), ("Application instructions", appTokens),
            ("Package instructions", packageTokens), ("Encoded schema", structureTokens),
            ("Base instructions", baseTokens), ("Complete structural instructions", fullTokens),
            ("Registered tools (include argument schemas)", toolTokens)] {
            diagnostics.append("\(label): \(value.map { "\($0) tokens" } ?? "not reported")")
        }
        try Task.checkCancellation()
        switch evaluationContextMode {
        case .automatic: break
        case .complete:
            return (full, diagnostics + ["Structure delivery: evaluation forced complete schema."])
        case .outline(let rootLimit):
            let limit = max(0, rootLimit)
            let reduced = composition.reduced(snapshot: context, rootLimit: limit)
            return (reduced, diagnostics + ["Structure delivery: evaluation forced outline (up to \(limit) root paths)."])
        }
        if let fullTokens, let toolTokens, let capacity {
            let total = fullTokens + toolTokens
            diagnostics.append("Initial context component sum (estimate): \(total) tokens")
            diagnostics.append("Estimated remaining context: \(capacity - total) tokens")
            if !SBJAIAdaptiveContext.fits(instructions: fullTokens, tools: toolTokens, capacity: capacity) {
                // Live values are optional context, not structural knowledge.
                // Preserve the configured schema before falling back to an outline.
                if structuralEncoding.includeDocumentInInstructions {
                    let schema = composition.schemaOnly(snapshot: context)
                    if let measured = try await sbjAIOptionalMetric({ try await backend.instructionTokenCount(for: schema) }),
                       SBJAIAdaptiveContext.fits(instructions: measured, tools: toolTokens, capacity: capacity) {
                        return (schema, diagnostics + ["Structure delivery: complete configured schema without optional document snapshot; \(measured) instruction tokens.",
                            "Estimated remaining context after adaptation: \(capacity - measured - toolTokens) tokens"])
                    }
                }
                // Preserve the entire domain, while reducing only structural context.
                // The root browser remains available even when no outline fits.
                for limit in [24, 12, 6, 0] {
                    let reduced = composition.reduced(snapshot: context, rootLimit: limit)
                    guard let measured = try await sbjAIOptionalMetric({ try await backend.instructionTokenCount(for: reduced) }) else { continue }
                    if SBJAIAdaptiveContext.fits(instructions: measured, tools: toolTokens, capacity: capacity) {
                        diagnostics.append("Structure delivery: adaptive outline (up to \(limit) root paths); \(measured) instruction tokens; full domain retained.")
                        diagnostics.append("Estimated remaining context after adaptation: \(capacity - measured - toolTokens) tokens")
                        return (reduced, diagnostics)
                    }
                }
                // If even the minimum context cannot leave the preferred reserve,
                // accept it only when there is still some generation space.
                let minimal = composition.reduced(snapshot: context, rootLimit: 0)
                if let measured = try await sbjAIOptionalMetric({ try await backend.instructionTokenCount(for: minimal) }),
                   toolTokens < capacity, measured < capacity - toolTokens {
                    diagnostics.append("Structure delivery: root discovery only; limited generation headroom.")
                    return (minimal, diagnostics)
                }
                // A tiny provider may fit the complete schema but not the longer
                // discovery policy. Preserve the complete schema in that case.
                if total < capacity { return (full, diagnostics + ["Structure delivery: full, limited generation headroom."]) }
                throw SBJAIInstructionBudgetFailure(tokens: total, capacity: capacity, diagnostics: diagnostics)
            }
        } else {
            diagnostics.append("Context preflight incomplete; relying on provider limits and session recovery.")
        }
        return (full, diagnostics + ["Structure delivery: \(structuralEncoding.name)"])
    }
}

@MainActor
func sbjAIOptionalMetric(_ read: () async throws -> Int?) async throws -> Int? {
    do { return try await read() }
    catch is CancellationError { throw CancellationError() }
    catch { return nil }
}

struct SBJAIInstructionBudgetFailure: LocalizedError {
    let tokens: Int
    let capacity: Int
    let diagnostics: [String]
    var errorDescription: String? {
        "The complete structural instructions and registered tools require approximately \(tokens) tokens; model context capacity is \(capacity). Even adaptive structural discovery could not fit the domain and tools."
    }
}
