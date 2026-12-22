/// Instruction contribution for the canonical path contract. Native tool
/// projections supply their own names and argument guides independently.
/// Keep coordination here, not the parameter schema or purpose descriptions.
/// Apple's prompt-design guidance favors focused tasks and a small number of
/// useful examples; test the complete dialogue, not a single lucky response.
/// https://developer.apple.com/videos/play/wwdc2025/248/
/// The model receives tool definitions, property guides, this policy and the
/// DataDefinition in its context. Distinguish model behavior guidance from
/// invariants enforceable by schema or actor. In an evaluation, begin with
/// the minimum coordination needed to select/refine a target and ask for
/// clarification; restore one instruction contribution at a time. Explicit
/// examples can serve as positive/negative selection tests, but must not
/// turn discovery into a mandatory fixed workflow.
/// https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window
struct SBJPathCommunicationInstructions {
	static let revision = 21
	struct Context {
		let capabilities: SBJAIInstructions.Capabilities
		let domainInstructions: String
		let enablesNaturalConversation: Bool
		let verbosity: SBJAIVerbosity
		let knowledgeGuidance: String?
		let encodingGuidance: String?
		let dataDefinition: String?
	}

	private let context: Context

	init(context: Context) { self.context = context }

	var instructions: SBJAIInstructions {
		let capabilities = context.capabilities.intersection([.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations])
		var guidance: [String] = []
		if capabilities.contains(.staticDiscovery) {
			let vocabulary = context.dataDefinition == nil ? "" : ", DataDefinition"
			guidance.append("For application targets, interpret terms using inherent knowledge\(vocabulary); tool evidence is authoritative for application structure and current state.")
			guidance.append("Use resolve to find addresses and describe to learn declared meaning or immediate children. Refine unmatched or unrecognized keys only when needed; resolve a single key when useful.")
			guidance.append("AddressKind distinguishes exactAddress, groupedAddresses and notAddressable. MatchKind reports key coverage, not intent. Incomplete exploration does not prove absence. Weight is structural correspondence, not intent.")
			guidance.append("Reuse exact paths directly. For grouped addresses select one alternative with its dependent subpath. An empty path addresses the root; numeric keys are not ordinals.")
		}
		if capabilities.contains(.runtimeSelection) || capabilities.contains(.runtimeReads) {
			guidance.append("Resolve stale addresses again before using them.")
		}
		if capabilities.contains(.staticDiscovery) && !capabilities.contains(.runtimeReads) {
			guidance.append("For an application resolution request, report the selected path or remaining ambiguity. Current values and changes are unavailable.")
		}
		if capabilities.contains(.runtimeReads) {
			guidance.append("Use read only when current values are needed. Read the narrowest exact path that answers the request. Read an entire collection only when its contents are needed. An ordered collection read discloses immediate ordinals.")
		}
		if capabilities.contains(.mutations) {
			guidance.append("Use write for a single assignment. Use transform for atomic changes; each operation addresses the preceding operation's resulting state.")
			guidance.append("Await required host approval. Conversation is not approval; a proposal is not a commit. Never retry an indeterminate outcome.")
		}
		if !capabilities.isEmpty {
			guidance.append("Answer when evidence satisfies the request. Seek additional evidence only when needed; do not repeat sufficient evidence. Correct invalid arguments using the tool schema; never bypass authorization.")
		}
		return SBJAIInstructions(context: .init(capabilities: capabilities,
			domainInstructions: context.domainInstructions, enablesNaturalConversation: context.enablesNaturalConversation, verbosity: context.verbosity,
			knowledgeGuidance: context.knowledgeGuidance, encodingGuidance: context.encodingGuidance,
			strategyGuidance: guidance.isEmpty ? nil : guidance.joined(separator: "\n"),
			dataDefinition: context.dataDefinition))
	}
}
