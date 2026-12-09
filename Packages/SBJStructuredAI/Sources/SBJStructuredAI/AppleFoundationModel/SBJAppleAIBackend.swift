#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAppleAIBackend: SBJAIGuidedReasoningBackend {
    let model: any LanguageModel
    let availability: @MainActor () -> SBJAssistantState

    var availabilityState: SBJAssistantState { model.assistantState(fallback: availability) }
    var providerName: String { model.assistantProviderName }
    func availabilityMessage(for state: SBJAssistantState) -> String? { model.assistantAvailabilityMessage(for: state) }
    var capabilityDiagnostics: [String] { model.assistantCapabilityDiagnostics }
    func makeGuidedReasoning() -> any SBJAIGuidedReasoning { SBJAppleGuidedInterpretation(model: model) }
    func prepare() async throws { try await model.prepareAssistantModel() }
    func tokenCount(for text: String) async throws -> Int? { try await model.tokenCount(for: text) }
    func instructionTokenCount(for text: String) async throws -> Int? { try await model.tokenCount(for: Instructions { text }) }
    func contextCapacity() async throws -> Int? { try await model.contextCapacity() }
    func contextLimit(for error: any Error) -> SBJAIContextLimit? {
        guard let error = error as? LanguageModelError, case .contextSizeExceeded(let details) = error else { return nil }
        return .init(tokenCount: details.tokenCount, contextSize: details.contextSize)
    }
    func makeTools(_ request: SBJAISessionToolsRequest) -> any SBJAISessionTools {
        let model = self.model
        let executor = request.executor(tokenCount: { try await model.tokenCount(for: $0) },
                                        contextCapacity: { try await model.contextCapacity() })
        let context = executor.context
        let tools: [any Tool] = request.toolIDs.compactMap { id -> (any Tool)? in
            switch id {
            case .readValue: return SBJAIReadValueTool(context: context)
            case .readKeys: return SBJAIReadKeysTool(context: context)
            case .readDescription: return SBJAIReadDescriptionTool(context: context)
            case .readCollectionState: return SBJAIReadCollectionStateTool(context: context)
            case .findPaths: return SBJAIFindPathsTool(context: context)
            case .discoverStructure: return SBJAIDiscoverStructureTool(context: context)
            case .findMembers: return SBJAIFindMembersTool(context: context)
            case .mutateValue:
                return executor.leafMutation.map { SBJAIMutateValueTool(context: context, propose: $0) }
            case .mutateCollection:
                return executor.collectionMutation.map { SBJAIMutateCollectionTool(context: context, propose: $0) }
            }
        }
        return SBJAppleAISessionTools(model: model, tools: tools)
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
private struct SBJAppleAISessionTools: SBJAISessionTools {
    let model: any LanguageModel
    let tools: [any Tool]
    var descriptors: [SBJAIToolDescriptor] {
        tools.map { .init(name: $0.name, description: $0.description, includesSchemaInInstructions: $0.includesSchemaInInstructions) }
    }
    func tokenCount() async throws -> Int? { try await model.tokenCount(for: tools) }
    func tokenCount(at index: Int) async throws -> Int? { try await model.tokenCount(for: [tools[index]]) }
    func makeSession(instructions: String, history: (any SBJAIHistory)?) -> any SBJAISession {
        let native = (history as? SBJAppleAIHistory).map { LanguageModelSession(model: model, tools: tools, transcript: $0.transcript) }
            ?? LanguageModelSession(model: model, tools: tools, instructions: instructions)
        return SBJAppleAISession(native: native)
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
private final class SBJAppleAISession: SBJAISession {
    let native: LanguageModelSession
    init(native: LanguageModelSession) { self.native = native }
    var history: any SBJAIHistory { SBJAppleAIHistory(transcript: native.transcript) }
    var initialHistory: any SBJAIHistory { SBJAppleAIHistory(transcript: Transcript(entries: native.transcript.prefix(1))) }
    func prewarm() { native.prewarm() }
    func respond(to prompt: String) async throws -> String {
        try await SBJAIEvaluationInferenceRecorder.measure("autonomous.respond", promptTokens: nil, instructionTokens: nil) {
            try await native.respond(to: prompt).content
        }
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAppleAIHistory: SBJAIHistory {
    let transcript: Transcript
    var diagnosticText: String { String(describing: transcript) }
    var entryCount: Int { Array(transcript).count }
    var toolNames: [String] { Self.nativeToolNames(in: transcript) }
    var toolDefinitionDiagnostics: [String] {
        for entry in transcript {
            if case .instructions(let instructions) = entry {
                return instructions.toolDefinitions.map { "Native tool definition: \($0.name)\nDescription: \($0.description)\nArgument schema: \(String(reflecting: $0.parameters))" }
            }
        }
        return []
    }
    func recoveryHistory() -> (any SBJAIHistory)? {
        Self.recoveryTranscript(transcript).map { SBJAppleAIHistory(transcript: $0) }
    }
    func turnDiagnostics(response: String) -> [String] { SBJAIProviderDiagnostics.turnDiagnostics(transcript, response: response) }
    /// Inspect native definitions rather than parsing the transcript's debug text.
    static func nativeToolNames(in transcript: Transcript) -> [String] {
        for entry in transcript {
            if case .instructions(let instructions) = entry {
                return instructions.toolDefinitions.map(\.name)
            }
        }
        return []
    }

    /// Retry only when completed conversation history can actually be removed.
    static func recoveryTranscript(_ transcript: Transcript) -> Transcript? {
        let entries = Array(transcript)
        let baseline = Transcript(entries: entries.prefix(1).filter {
            if case .instructions = $0 { return true }
            return false
        })
        let condensed = condensedTranscript(transcript)
        guard Array(condensed).count > Array(baseline).count else { return nil }
        if Array(condensed).count < entries.count { return condensed }
        return baseline
    }

    /// Retain the original instructions and at most two complete prompt transactions.
    /// Keep all native entries between each prompt and its completed response.
    static func condensedTranscript(_ transcript: Transcript) -> Transcript {
        let entries = Array(transcript)
        var retained: [Transcript.Entry] = []
        if let first = entries.first, case .instructions = first { retained.append(first) }
        let starts = entries.indices.filter { index in
            if case .prompt = entries[index] { return true }
            return false
        }
        var completed: [ArraySlice<Transcript.Entry>] = []
        for (offset, start) in starts.enumerated() {
            let end = offset + 1 < starts.count ? starts[offset + 1] : entries.count
            let turn = entries[start..<end]
            if let last = turn.last, case .response = last { completed.append(turn) }
        }
        for turn in completed.suffix(2) { retained.append(contentsOf: turn) }
        return Transcript(entries: retained)
    }

}
#endif
