import Foundation

// Diagnostic rendering of the neutral provider contract. JSON is readable;
// non-JSON binary remains losslessly represented as base64.
// This is not the structural communication encoding or a native transcript.
extension Data {
    var providerAuditPayload: String {
        if let object = try? JSONSerialization.jsonObject(with: self, options: [.fragmentsAllowed]),
           let rendered = try? JSONSerialization.data(withJSONObject: object, options: [.fragmentsAllowed, .prettyPrinted, .sortedKeys]) {
            return String(decoding: rendered, as: UTF8.self)
        }
        return "base64: " + base64EncodedString()
    }
}

extension SBJAIProviderSessionConfiguration {
    var auditRegistrationDescription: String {
        let path = !tools.isEmpty && tools.allSatisfy { SBJPathTool(rawValue: $0.name)?.definition == $0 }
        return "Registration mode: \(path ? "resolved-path contract" : "implemented contract")\nCommunication: \(communication)"
    }
}

extension SBJAIToolDefinition {
    var auditContents: [SBJAuditContent] {
        [.init(name: "Neutral tool \(name) description", text: description),
         .init(name: "Neutral tool \(name) schema", text: schema.providerAuditPayload)]
    }

    var auditDescription: String {
        "Name: \(name.debugDescription), description: \(description.debugDescription), schema:\n\(schema.providerAuditPayload)"
    }
}

extension SBJAIModelInput {
    var auditContents: [SBJAuditContent] {
        var contents: [SBJAuditContent] = []
        for message in messages {
            switch message {
            case .user(let text): contents.append(.init(name: "User", text: text))
            case .context(let text): contents.append(.init(name: "Context", text: text))
            case .historicalTurn(let user, let assistant):
                contents.append(.init(name: "Prior user", text: user))
                contents.append(.init(name: "Prior assistant", text: assistant))
            case .toolResult(let id, let content): contents.append(.init(name: "Tool result \(id)", text: content))
            }
        }
        contents.append(contentsOf: tools.flatMap(\.auditContents))
        if let responseSchema { contents.append(.init(name: "Response schema", text: responseSchema.providerAuditPayload)) }
        return contents
    }

    var auditDescription: String {
        "Messages: \(String(reflecting: messages))\nTools:\n\(tools.map(\.auditDescription).joined(separator: "\n\n"))\nResponse schema:\n\(responseSchema?.providerAuditPayload ?? "none")"
    }
}

extension SBJAIModelOutput {
    var auditDescription: String {
        switch self {
        case .text(let text): return text
        case .structured(let data): return "Structured:\n\(data.providerAuditPayload)"
        case .toolCalls(let calls, let text):
            return "Calls:\n\(calls.map { "id: \($0.id.debugDescription), name: \($0.name.debugDescription), arguments:\n\($0.arguments.providerAuditPayload)" }.joined(separator: "\n\n"))\nText: \(String(reflecting: text))"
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
        let path = effectivePathTooling != nil
        let knowledge = knowledgeIntegration
        let vocabulary = knowledge.vocabularyOptions.map { "aliases=\($0.aliases), summary=\($0.summary), description=\($0.description), structural=\($0.structural), enumValues=\($0.enumValues)" }
        return "Instruction revision: \(path ? SBJPathCommunicationInstructions.revision : SBJAIInstructions.revision)\nTooling revision: \(path ? SBJPathTool.revision : SBJStructuralTool.revision)\nAudit reporting revision: \(SBJAIAudit.reportingRevision)\nRequested model: \(selection)\nRequested communication: \(communication)\nTooling strategy: \(effectivePathTooling.map { String(describing: $0) } ?? "legacy custom provider")\nKnowledge integration: \(knowledge.schema)\nRequested nomenclature: \(knowledge.nomenclature)\(vocabulary.map { "\nDataDefinition: " + $0 } ?? "")\nEncoding: \(encoding)\nVerbosity: \(verbosity)\nInstruction examples: \(includesInstructionExamples)"
    }
}
