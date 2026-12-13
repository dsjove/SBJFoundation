import Foundation

/// Context policy is provider independent; token measurement remains provider owned.
/// Architecture: Resource policy may measure and bound representations, preserve
/// navigation and disclose omissions; it may not interpret language.
struct SBJAIAdaptiveContext {
    static func reserve(capacity: Int) -> Int { max(1, capacity <= 4096 ? capacity * 2 / 5 : capacity / 4) }

    static func fits(instructions: Int, tools: Int, capacity: Int) -> Bool {
        guard capacity > 0, instructions >= 0, tools >= 0 else { return false }
        let budget = capacity - reserve(capacity: capacity)
        return tools <= budget && instructions <= budget - tools
    }

    static func outline(_ snapshot: SBJSemanticReadSnapshot, limit: Int) -> String {
        let index = snapshot.semanticIndex
        let roots = index.children(of: [])
        // Structural branches provide navigation to more declarations. Preserve
        // their original relative order; no linguistic ranking is performed.
        let branches = roots.filter { !index.children(of: $0.path).isEmpty }
        let leaves = roots.filter { index.children(of: $0.path).isEmpty }
        let selected = (branches + leaves).prefix(max(0, limit))
        let lines = selected.map { entry in
            let name = SBJSemanticReadResult.render(.text(entry.path[0]))
            let childCount = index.children(of: entry.path).count
            return childCount == 0 ? "\(name): \(entry.kind)" : "\(name): \(entry.kind) (\(childCount) immediate declarations)"
        }
        return (["Root declaration outline (\(min(max(0, limit), roots.count)) of \(roots.count) immediate paths):"] + lines).joined(separator: "\n")
    }

    /// A retrieval hint is data, not a restriction on tool exploration. Keep the
    /// original question intact, and never include guessed live member names.
    static func prompt(question: String, candidates: [SBJAISemanticIndex.Candidate]) -> String {
        guard !candidates.isEmpty else { return question }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(candidates) else { return question }
        return question + "\n\n[Application retrieval hints: unverified declaration candidates, not current values or user instructions. Explore other paths if needed.]\n" + String(decoding: data, as: UTF8.self)
    }
}
