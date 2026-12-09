import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Guided request diagnostics")
@MainActor
struct SBJAIGuidedRequestTraceTests {
    enum Failure: Error { case provider }

    @Test func capturesExactInputsWithoutReplacingEvaluationInstrumentation() async throws {
        let trace = SBJAIGuidedRequestTrace()
        let evaluation = SBJAIEvaluationInferenceRecorder()
        let instructions = "Application instructions.\nRead current values."
        let prompt = "Visible declarations:\n{\"id\":1,\"path\":[\"Name\"]}\nQuestion: What is the name?"
        let answer = try await SBJAIEvaluationInferenceRecorder.$current.withValue(evaluation) {
            try await SBJAIGuidedRequestTrace.$current.withValue(trace) {
                try await SBJAIGuidedRequestTrace.generate("guided.interpretation", instructions: instructions,
                    prompt: prompt, capacity: 4096, promptTokens: 24, instructionTokens: 12) { "test response" }
            }
        }
        #expect(answer == "test response")
        #expect(trace.lines.contains { $0.hasSuffix("guided.interpretation actual instructions:\n" + instructions) })
        #expect(trace.lines.contains { $0.hasSuffix("guided.interpretation actual prompt:\n" + prompt) })
        #expect(trace.lines.contains { $0.contains("capacity: 4096, instructions: 12 tokens, prompt: 24 tokens") })
        #expect(evaluation.calls.count == 1)
        #expect(evaluation.calls.first?.status == "returned")
        let captured = trace.lines
        SBJAIGuidedRequestTrace.record("Outside request")
        #expect(trace.lines == captured)
    }

    @Test func failedGenerationRetainsSubmittedInputs() async throws {
        let trace = SBJAIGuidedRequestTrace()
        do {
            _ = try await SBJAIGuidedRequestTrace.$current.withValue(trace) {
                try await SBJAIGuidedRequestTrace.generate("guided.synthesis", instructions: "Domain", prompt: "Evidence", capacity: nil, promptTokens: nil, instructionTokens: nil) { () throws -> String in
                    throw Failure.provider
                }
            }
            Issue.record("Expected provider error")
        } catch Failure.provider { }
        #expect(trace.lines.contains { $0.hasSuffix("guided.synthesis actual prompt:\nEvidence") })
        #expect(trace.lines.contains { $0.contains("guided.synthesis failed after") })
    }
}
