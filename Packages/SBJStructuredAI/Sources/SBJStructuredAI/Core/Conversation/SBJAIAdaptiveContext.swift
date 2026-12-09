import Foundation
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

/// Context policy is provider independent; token measurement remains provider owned.
struct SBJAIAdaptiveContext {
    static func reserve(capacity: Int) -> Int { max(1, capacity <= 4096 ? capacity * 2 / 5 : capacity / 4) }

    static func fits(instructions: Int, tools: Int, capacity: Int) -> Bool {
        guard capacity > 0, instructions >= 0, tools >= 0 else { return false }
        let budget = capacity - reserve(capacity: capacity)
        return tools <= budget && instructions <= budget - tools
    }

    static func outline(_ snapshot: SBJSemanticReadSnapshot, limit: Int) -> String {
        let roots = snapshot.semanticIndex.entries.filter { $0.path.count == 1 }
        let lines = roots.prefix(max(0, limit)).map { entry in
            let name = SBJSemanticReadResult.render(.text(entry.path[0]))
            return "\(name): \(entry.kind)"
        }
        return (["Root declaration outline (\(min(max(0, limit), roots.count)) of \(roots.count) immediate paths):"] + lines).joined(separator: "\n")
    }

    static func language(of text: String) -> String? {
        #if canImport(NaturalLanguage)
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let language = recognizer.dominantLanguage,
              let confidence = recognizer.languageHypotheses(withMaximum: 1)[language], confidence >= 0.7 else { return nil }
        return language.rawValue
        #else
        return nil
        #endif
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
