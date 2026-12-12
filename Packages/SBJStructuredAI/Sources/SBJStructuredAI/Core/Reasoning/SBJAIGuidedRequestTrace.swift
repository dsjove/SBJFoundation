import Foundation

/// Request-local diagnostics. This records host-visible requests and responses,
/// not the provider's hidden schema, internal inference, or chain of thought.
/// A stopped request's recorder is detached; late results cannot reach a new turn.
@MainActor
final class SBJAIGuidedRequestTrace {
    @TaskLocal static var current: SBJAIGuidedRequestTrace?
    private(set) var lines: [String] = []
    private var attempt = 0

    static func record(_ message: String) {
        guard let trace = current, !Task.isCancelled else { return }
        let prefix = trace.attempt == 0 ? "Guided trace" : "Guided trace attempt \(trace.attempt)"
        trace.lines.append("\(prefix): \(message)")
    }

    static func recordJSON<T: Encodable>(_ label: String, _ value: T) {
        guard current != nil, !Task.isCancelled else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        do { record(label + ":\n" + String(decoding: try encoder.encode(value), as: UTF8.self)) }
        catch { record("\(label): diagnostic encoding failed: \(String(describing: error))") }
    }

    static func beginAttempt(_ number: Int, request: SBJAIInterpretationRequest,
                             candidates: [SBJAISemanticIndex.Candidate]) {
        guard let trace = current, !Task.isCancelled else { return }
        trace.attempt = number
        record("Host projection before provider budgeting: \(request.declarations.count) address rows from \(request.catalogCount) templates. IDs are 1-based.")
        recordJSON("Ranked retrieval candidates in order (score, lexical, embedding when available)", candidates)
        recordJSON("Host projection paths in ID order (not proof of provider delivery)", request.declarations.map(\.address))
        if !request.feedback.isEmpty { record("Actor feedback supplied to strategy:\n" + request.feedback) }
        record("Host strategy instructions (before provider-specific adaptation):\n" + request.instructions)
    }

    /// Capture exactly the strings submitted by this adapter, while preserving
    /// the existing evaluation instrumentation even outside a diagnostic turn.
    static func generate<T>(_ stage: String, instructions: String, prompt: String,
                            capacity: Int?, promptTokens: Int?, instructionTokens: Int?,
                            operation: @MainActor () async throws -> T) async throws -> T {
        guard current != nil else {
            return try await SBJAIEvaluationInferenceRecorder.measure(stage, promptTokens: promptTokens, instructionTokens: instructionTokens, operation: operation)
        }
        record("\(stage) submitted (capacity: \(capacity.map(String.init) ?? "unknown"), instructions: \(instructionTokens.map(String.init) ?? "unknown") tokens, prompt: \(promptTokens.map(String.init) ?? "unknown") tokens). Provider-generated schema/hidden overhead not included.")
        record("\(stage) actual instructions:\n" + instructions)
        record("\(stage) actual prompt:\n" + prompt)
        let started = ContinuousClock.now
        do {
            let result = try await SBJAIEvaluationInferenceRecorder.measure(stage, promptTokens: promptTokens, instructionTokens: instructionTokens, operation: operation)
            record("\(stage) returned in \(started.duration(to: .now)).")
            return result
        } catch {
            record("\(stage) failed after \(started.duration(to: .now)): \(String(reflecting: error))")
            throw error
        }
    }
}
