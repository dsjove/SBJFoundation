import Foundation

// Diagnostic rendering of the neutral provider contract. Binary provider schema
// and argument bytes are preserved verbatim in base64, not merely counted.
// This is not the structural communication encoding or a native transcript.
extension SBJAIProviderSessionConfiguration {
    var auditDescription: String {
        "Communication: \(communication)\nInstructions: \(instructions.debugDescription)\nTools: \(tools.map(\.auditDescription))"
    }
}

private extension SBJAIToolDefinition {
    var auditDescription: String {
        "Name: \(name.debugDescription), description: \(description.debugDescription), schema(base64): \(schema.base64EncodedString())"
    }
}

extension SBJAIModelInput {
    var auditDescription: String {
        "Messages: \(String(reflecting: messages))\nTools: \(tools.map(\.auditDescription))\nResponse schema(base64): \(responseSchema?.base64EncodedString() ?? "none")"
    }
}

extension SBJAIModelOutput {
    var auditDescription: String {
        switch self {
        case .text(let text): return text
        case .structured(let data): return "Structured(base64): \(data.base64EncodedString())"
        case .toolCalls(let calls, let text):
            return "Calls: \(calls.map { "id: \($0.id.debugDescription), name: \($0.name.debugDescription), arguments(base64): \($0.arguments.base64EncodedString())" })\nText: \(String(reflecting: text))"
        }
    }
}

// Configuration metadata for interpreting exported ratings alongside the audit.
// Model selection is a request, not a claim about the provider's exact model revision.
extension SBJAIConfiguration {
    @MainActor
    var auditSelectionDescription: String {
        let selection: String
        switch model {
        case .none: selection = "none"
        case .system: selection = "system"
        case .privateCloudCompute: selection = "privateCloudCompute"
        case .resource: selection = "resource" // Do not disclose a local resource URL.
        case .provider(let provider): selection = "provider (\(String(reflecting: type(of: provider))))"
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        case .injected(let native): selection = "injected (\(String(reflecting: type(of: native.instance))))"
        #endif
        }
        return "Requested model: \(selection)\nRequested communication: \(communication)\nRequested schema: \(initialSchema)\nRequested nomenclature: \(nomenclature)\nEncoding: \(encoding)\nVerbosity: \(verbosity)\nInstruction examples: \(includesInstructionExamples)"
    }
}
