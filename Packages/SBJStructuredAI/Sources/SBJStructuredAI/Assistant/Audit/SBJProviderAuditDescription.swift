import Foundation

extension SBJAIProviderSessionConfiguration {
	var auditRegistrationDescription: String {
		let path = !tools.isEmpty && tools.allSatisfy { SBJPathTool(rawValue: $0.name)?.definition == $0 }
		return "Registration mode: \(path ? "resolved-path contract" : "text-only")\nCommunication: native typed tools\nStreams responses: \(streamsResponses)\nMaximum response tokens: \(maximumResponseTokens)"
	}
}

extension SBJAIToolDefinition {
	var auditContents: [SBJAuditContent] {
		[.init(name: "Tool \(name) description", text: description)]
	}

	var auditDescription: String {
		"Name: \(name.debugDescription), description: \(description.debugDescription)"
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
		return "Instruction revision: \(SBJPathCommunicationInstructions.revision)\nTooling revision: \(SBJPathTool.revision)\nAudit reporting revision: \(SBJAIAudit.reportingRevision)\nRequested model: \(selection)\nRequested communication: native typed tools\nStreams responses: \(streamsResponses)\nTooling: canonical\nTool scope: \(toolScope)\nTraversal order: \(traversalOrder)\nKnowledge integration: \(knowledge.schema)\nAutomatic vocabulary reserve: \(automaticVocabularyReserveTokens)\nResponse reserve: \(responseReserveTokens)\nResource limits: \(resourceLimits)\(vocabulary.map { "\nDataDefinition: " + $0 } ?? "")\nDataDefinition encoding: YAML\nNatural conversation: \(enablesNaturalConversation)\nVerbosity: \(verbosity)"
	}
}
