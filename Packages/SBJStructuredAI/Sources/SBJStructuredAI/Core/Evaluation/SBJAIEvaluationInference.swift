import Foundation

/// Host-visible generation calls, not internal provider inference passes.
/// Input token counts exclude provider-specific hidden schema/history overhead.
public struct SBJAIEvaluationInferenceCall: Sendable, Codable {
    public let stage: String
    public let promptTokens: Int?
    public let instructionTokens: Int?
    public internal(set) var seconds: Double?
    public internal(set) var status: String
}

/// Evaluation-only instrumentation inherited by the assistant's request task.
/// A snapshot of pending calls remains observable when cancellation is delayed.
@MainActor
final class SBJAIEvaluationInferenceRecorder {
    @TaskLocal static var current: SBJAIEvaluationInferenceRecorder?
    private(set) var calls: [SBJAIEvaluationInferenceCall] = []

    static func measure<T>(_ stage: String, promptTokens: Int?, instructionTokens: Int?,
                           operation: @MainActor () async throws -> T) async throws -> T {
        guard let recorder = current else { return try await operation() }
        let index = recorder.calls.count
        let started = ContinuousClock.now
        recorder.calls.append(.init(stage: stage, promptTokens: promptTokens, instructionTokens: instructionTokens, seconds: nil, status: "running"))
        do {
            let result = try await operation()
            recorder.calls[index].status = Task.isCancelled ? "cancelled" : "returned"
            recorder.calls[index].seconds = SBJAIEvaluation.seconds(started.duration(to: .now))
            return result
        } catch {
            recorder.calls[index].status = error is CancellationError || Task.isCancelled ? "cancelled" : "failed"
            recorder.calls[index].seconds = SBJAIEvaluation.seconds(started.duration(to: .now))
            throw error
        }
    }
}
