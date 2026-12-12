import Foundation
import Observation

/// Presentation diagnostics and per-turn evaluation evidence.
@MainActor
@Observable
final class SBJAICoordinatorDiagnostics {
    @ObservationIgnored var snapshotDiagnosticCache: [String]?
    var tokenDiagnostics: [String] = []
    var registeredToolNames: [String] = []
    var toolTrace: SBJAIToolTrace?
    var executionDiagnostics: [String] = []
    @ObservationIgnored var activeGuidedTrace: SBJAIGuidedRequestTrace?
    var evaluationToolCalls: [SBJAIEvaluationToolCall] = []
    var evaluationMetrics = SBJAIEvaluationTurnMetrics()
    var activeTraceAttempt: (trace: SBJAIToolTrace, offset: Int, attempt: Int)?
    var frameworkTranscript: String?

    func lines(snapshot: SBJSemanticReadSnapshot?, encoding: any SBJStructuralEncoding, matchingName: String) -> [String] {
        guard let snapshot else { return [SBJAIBuildIdentity.diagnostic] + tokenDiagnostics + executionDiagnostics }
        let lines: [String]
        if let cached = snapshotDiagnosticCache { lines = cached }
        else {
            lines = snapshotDiagnostics(for: snapshot, structuralEncoding: encoding, matchingName: matchingName)
            snapshotDiagnosticCache = lines
        }
        return lines + tokenDiagnostics + executionDiagnostics
    }

    private func snapshotDiagnostics(for context: SBJSemanticReadSnapshot, structuralEncoding: any SBJStructuralEncoding, matchingName: String) -> [String] {
        [
            SBJAIBuildIdentity.diagnostic,
            "Static structure: \(context.rootType), \(context.declarationCount) declarations, \(context.entries.count) snapshot nodes",
            "Structural encoding: \(structuralEncoding.name)",
            "Semantic index: \(context.semanticIndex.entries.count) entries, strategy: \(matchingName)",
            "Encoded schema: \(structuralEncoding.encodeKeyPaths(context).utf8.count) UTF-8 bytes",
            "Encoded document (\(structuralEncoding.includeDocumentInInstructions ? "requested by encoding" : "not requested by encoding")): \(structuralEncoding.encodeDocument(context).utf8.count) UTF-8 bytes",
        ]
    }
    func recordNativeToolDiagnostics(_ transcript: any SBJAIHistory, expected: [String]) {
        let native = transcript.toolNames
        tokenDiagnostics.removeAll { $0.hasPrefix("Native transcript tools:") || $0.hasPrefix("Tool registration mismatch:") }
        tokenDiagnostics.append("Native transcript tools: " + (native.isEmpty ? "(none reported)" : native.joined(separator: ", ")))
        if Set(expected) != Set(native) {
            tokenDiagnostics.append("Tool registration mismatch: expected " + expected.joined(separator: ", "))
        }
    }

    func beginTurn(guidedTrace: SBJAIGuidedRequestTrace?) {
        executionDiagnostics = []
        tokenDiagnostics.removeAll { $0.hasPrefix("Latest ") || $0.hasPrefix("Context recovery:") || $0.hasPrefix("Native transcript may omit") }
        frameworkTranscript = nil
        activeTraceAttempt = nil
        activeGuidedTrace = guidedTrace
        evaluationToolCalls = []
        evaluationMetrics = .init()
    }

    func clearDocument() {
        toolTrace = nil
        activeTraceAttempt = nil
        executionDiagnostics = []
        snapshotDiagnosticCache = nil
        tokenDiagnostics = []
        frameworkTranscript = nil
    }
}
