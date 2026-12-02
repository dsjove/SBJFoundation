#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension LanguageModel {
    var assistantCapabilityDiagnostics: [String] {
        [
            "Declared capability — tool calling: \(capabilities.contains(.toolCalling))",
            "Declared capability — guided generation: \(capabilities.contains(.guidedGeneration))",
            "Declared capability — reasoning: \(capabilities.contains(.reasoning))"
        ]
    }
}

/// Read-only diagnostics. Does not parse or execute model-generated tool markup.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
enum SBJAIProviderDiagnostics {
    private static let markers = ["<tool_call>", "</tool_call>", "<tool>", "</tool>", "<tools>", "</tools>", "<tool_response>", "</tool_response>"]

    static func markerSummary(_ text: String) -> String {
        let found = markers.filter { text.contains($0) }
        return found.isEmpty ? "none" : found.joined(separator: ", ")
    }

    static func turnDiagnostics(_ transcript: Transcript, response: String) -> [String] {
        var callEntries = 0
        var outputs = 0
        for entry in transcript.reversed() {
            if case .prompt = entry { break }
            if case .toolCalls = entry { callEntries += 1 }
            if case .toolOutput = entry { outputs += 1 }
        }
        return ["Latest turn tool diagnostics: \(callEntries) native tool-call entries, \(outputs) native tool outputs",
                "Latest response tool markup: \(markerSummary(response)) (literal text, not executed)"]
    }
}
#endif
