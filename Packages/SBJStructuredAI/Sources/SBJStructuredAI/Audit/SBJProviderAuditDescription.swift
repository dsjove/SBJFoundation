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
        return "Registration mode: \(path ? "resolved-path contract" : "text-only")\nCommunication: \(communication)\nStreams responses: \(streamsResponses)\nMaximum response tokens: \(maximumResponseTokens)\nMaximum guided correction attempts: \(maximumGuidedCorrectionAttempts)"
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
        return contents
    }

    var auditDescription: String {
        "Messages: \(String(reflecting: messages))"
    }
}

extension SBJAIModelOutput {
    var auditDescription: String {
        switch self {
        case .text(let text): return text
        case .toolCalls(let calls):
            return "Calls:\n\(calls.map { "id: \($0.id.debugDescription), name: \($0.name.debugDescription), arguments:\n\($0.arguments.providerAuditPayload)" }.joined(separator: "\n\n"))"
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
        case .provider(let provider): selection = "provider (\(String(reflecting: type(of: provider))))"
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        case .injected(let native): selection = "injected (\(String(reflecting: type(of: native.instance))))"
        #endif
        }
        let knowledge = knowledgeIntegration
        let vocabulary = knowledge.vocabularyOptions.map { "aliases=\($0.aliases), summary=\($0.summary), description=\($0.description), structural=\($0.structural), enumValues=\($0.enumValues)" }
        return "Instruction revision: \(SBJPathCommunicationInstructions.revision)\nTooling revision: \(SBJPathTool.revision)\nAudit reporting revision: \(SBJAIAudit.reportingRevision)\nRequested model: \(selection)\nRequested communication: \(communication)\nStreams responses: \(streamsResponses)\nTooling strategy: \(toolingStrategy)\nTool scope: \(toolScope)\nKnowledge integration: \(knowledge.schema)\nAutomatic vocabulary reserve: \(automaticVocabularyReserveTokens)\nResponse reserve: \(responseReserveTokens)\nResource limits: \(resourceLimits)\nRequested nomenclature: \(knowledge.nomenclature)\(vocabulary.map { "\nDataDefinition: " + $0 } ?? "")\nEncoding: \(encoding)\nNatural conversation: \(enablesNaturalConversation)\nVerbosity: \(verbosity)\nInstruction examples: \(includesInstructionExamples)"
    }
}
