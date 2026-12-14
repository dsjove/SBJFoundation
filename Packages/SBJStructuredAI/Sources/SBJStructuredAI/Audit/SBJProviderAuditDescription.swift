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
