import Foundation
import SBJStructuredSemantics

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
		case .provider(let provider): selection = "provider (\(String(describing: type(of: provider))))"
		#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
		case .injected(let native): selection = "injected (\(String(describing: type(of: native.instance))))"
		#endif
		}
		let knowledge = knowledgeIntegration
		let vocabulary = knowledge.vocabularyOptions.map { "aliases=\($0.aliases), summary=\($0.summary), description=\($0.description), structural=\($0.structural), enumValues=\($0.enumValues)" }
		return "Instruction revision: \(SBJPathCommunicationInstructions.revision)\nTooling revision: \(SBJPathTool.revision)\nAudit reporting revision: \(SBJAIAudit.reportingRevision)\nRequested model: \(selection)\nRequested communication: native typed tools\nStreams responses: \(streamsResponses)\nPrewarms session: \(prewarmsSession)\nRecords tool metadata: \(recordsToolMetadata)\nTooling: canonical\nTool scope: \(toolScope)\nTraversal order: \(traversalOrder)\nKnowledge integration: \(knowledge.schema)\nAutomatic vocabulary reserve: \(automaticVocabularyReserveTokens)\nResponse reserve: \(responseReserveTokens)\nResource limits:\n\(resourceLimits)\(vocabulary.map { "\nDataDefinition: " + $0 } ?? "")\nDataDefinition encoding: YAML\nNatural conversation: \(enablesNaturalConversation)\nVerbosity: \(verbosity)"
	}
}

// Diagnostic display only. Do not use these strings as a tool schema, a
// provider request, an execution address or an authoritative resource measure.
private func auditMember(_ member: SBJSemanticMemberReference) -> SBJEncodingNode {
	switch member {
	case .key(let key): .string(key)
	case .ordinal(let ordinal): .integer(ordinal)
	}
}

private func auditPath(_ path: SBJResolvedKeyPath) -> String {
	SBJEncodingNode.array(path.components.map(auditMember)).flow
}

private func auditValue(_ value: SBJSchemaValue?) -> String {
	value.map { $0.encodingNode.flow } ?? "not supplied"
}

private func auditDestination(_ destination: SBJSemanticInsertDestination) -> String {
	switch destination {
	case .ordinal(let ordinal): "ordinal \(ordinal)"
	case .first: "first"
	case .last: "last"
	}
}

private func auditDestination(_ destination: SBJSemanticMoveDestination) -> String {
	switch destination {
	case .ordinal(let ordinal): "ordinal \(ordinal)"
	case .first: "first"
	case .last: "last"
	case .up: "up"
	case .down: "down"
	}
}

private func auditTransformation(_ operation: SBJSemanticTransformation) -> String {
	switch operation {
	case .write(let path, let value):
		"write \(auditPath(path)); value: \(auditValue(value))"
	case .remove(let path):
		"remove \(auditPath(path))"
	case .removeMember(let collection, let member):
		"removeMember \(auditPath(collection)); member: \(auditMember(member).flow)"
	case .insert(let collection, let destination, let value):
		"insert \(auditPath(collection)); destination: \(auditDestination(destination)); value: \(auditValue(value))"
	case .move(let collection, let member, let destination):
		"move \(auditPath(collection)); member: \(auditMember(member).flow); destination: \(auditDestination(destination))"
	}
}

/// The request's existing reflected size participates in argument admission.
/// Do not change that guard indirectly by conforming the request itself to
/// CustomStringConvertible. Use this explicitly at the diagnostic boundary.
extension SBJPathRequest {
	var auditDescription: String {
		switch self {
		case .resolve(let keys):
			"resolve\nkeys: \(SBJEncodingNode.list(keys, SBJEncodingNode.string).flow)"
		case .describe(let path):
			"describe\npath: \(auditPath(path))"
		case .read(let path):
			"read\npath: \(auditPath(path))"
		case .write(let path, let value):
			"write\npath: \(auditPath(path))\nvalue: \(auditValue(value))"
		case .transform(let operations):
			"transform\n" + operations.enumerated().map { "\($0.offset + 1). \(auditTransformation($0.element))" }.joined(separator: "\n")
		case .invoke(let path, let method, let arguments):
			"invoke\npath: \(auditPath(path))\nmethod: \(method)\narguments: \(SBJEncodingNode.array(arguments.map(\.encodingNode)).flow)"
		}
	}
}

// Reuse the canonical evidence rendering rather than maintain a second
// serialization protocol. Include internal semantic facts intentionally
// omitted from that projection for diagnosis of the actor's actual result.
extension SBJPathResponse: CustomStringConvertible {
	public var description: String {
		let name: String
		var details: [String] = []
		switch self {
		case .resolve(let evidence):
			name = "resolve"
			details.append("searchComplete: \(evidence.result.searchComplete)")
			details.append("expansionsComplete: \(evidence.result.expansionsComplete)")
			for (index, candidate) in evidence.candidates.enumerated() {
				details.append("Candidate \(index + 1): weight=\(candidate.weight), resolved=\(candidate.resolved)")
			}
		case .describe(let result):
			name = "describe"
			details.append("hasValue: \(result.hasValue), hasChildren: \(result.hasChildren), isAtomic: \(result.isAtomic)")
			if let type = result.valueTypeName { details.append("valueType: \(type)") }
		case .read: name = "read"
		case .write: name = "write"
		case .transform: name = "transform"
		case .invoke: name = "invoke"
		case .failure: name = "failure"
		}
		return ([name, encodingNode.flow] + details).joined(separator: "\n")
	}
}

extension SBJAICommandAcknowledgment: CustomStringConvertible {
	public var description: String {
		switch self {
		case .executed(let message): "executed: \(message)"
		case .notExecuted(let message): "not executed: \(message)"
		case .indeterminate(let message): "indeterminate: \(message)"
		}
	}
}

extension SBJSchemaExecutionReceipt: CustomStringConvertible {
	var description: String {
		var sections = ["Proposal: \(proposalID)"]
		switch disposition {
		case .committed(let revision):
			sections.append("Status: committed\nDocument: \(revision.documentID)\nRevision: \(revision.revision)")
		case .rejected: sections.append("Status: rejected")
		case .invalidated: sections.append("Status: invalidated")
		case .dispatched: sections.append("Status: dispatched")
		case .acknowledged(let acknowledgment): sections.append("Status: \(acknowledgment)")
		}
		for change in changes {
			sections.append("Path: \(SBJEncodingNode.list(change.path, SBJEncodingNode.string).flow)\nLocation: \(SBJEncodingNode.list(change.location, SBJEncodingNode.string).flow)\nBefore: \(auditValue(change.before))\nAfter: \(auditValue(change.after))")
		}
		sections.append("Details omitted: \(detailsOmitted)")
		return sections.joined(separator: "\n")
	}
}
