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
	static let revision = 32
	struct Context {
		let capabilities: SBJAIInstructions.Capabilities
		let domainInstructions: String
		let enablesNaturalConversation: Bool
		let verbosity: SBJAIVerbosity
		let knowledgeGuidance: String?
		let encodingGuidance: String?
		let dataDefinition: String?
		var prospectiveAutomatic: Bool = false
	}

	private let context: Context

	init(context: Context) { self.context = context }

	var instructions: SBJAIInstructions {
		let capabilities = context.capabilities.intersection([.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations, .commands])
		var guidance: [String] = []
		if capabilities.contains(.staticDiscovery) {
			let vocabulary = context.dataDefinition == nil ? "" : ", DataDefinition"
			guidance.append("For application targets, interpret terms using inherent knowledge\(vocabulary); tool evidence is authoritative for application structure and current state.")
			guidance.append("Use resolve to find addresses and describe to discover meaning and immediate semantic members, including live collection names. Resolve can use runtime names. Refine unmatched or unrecognized keys when needed; resolve a single key when useful.")
			guidance.append("Full matches cover every supplied key, not necessarily an addressable target. Grouped addresses represent alternatives. Refine ambiguous intent with the user; complete=false means more matches or alternatives may exist.")
			guidance.append("Reuse exact paths from evidence. Each path addresses one thing; an empty path addresses the root. Numeric keys are not ordinals. Declared type and constraints are not current values or authorization.")
		}
		if capabilities.contains(.runtimeSelection) || capabilities.contains(.runtimeReads) {
			guidance.append("Resolve stale addresses again before using them.")
		}
		if capabilities.contains(.staticDiscovery) && !capabilities.contains(.runtimeReads) {
			guidance.append("For an application resolution request, report the selected path or remaining ambiguity. Application current values and changes are unavailable; general conversation is unaffected.")
		}
		if capabilities.contains(.runtimeReads) {
			guidance.append("Use read only when current values are needed, at the narrowest exact path. Member summaries are not complete values; use their explicit paths when more detail is needed.")
		}
		if capabilities.contains(.mutations) || capabilities.contains(.commands) {
			guidance.append("Provide scalar values for the declared destination or parameter type. Use exact literal strings for precision, native null only for explicit absence. Do not copy read-value tags or encode objects as strings.")
		}
		if capabilities.contains(.mutations) {
			if context.prospectiveAutomatic {
				guidance.append("Use write for one scalar assignment to the declared destination. Applied means the setter returned, not that physical feedback confirms the requested value. Read current feedback when needed. Never retry an indeterminate outcome.")
			} else {
				if !capabilities.contains(.commands) {
					guidance.append("Use write for one scalar assignment.")
				}
				guidance.append("Use transform for ordered scalar assignments, removal, movement or insertion with a scalar or declared default; each operation addresses the preceding operation's resulting state.")
				guidance.append("Await required host approval. Conversation is not approval; a proposal is not a commit. Never retry an indeterminate outcome.")
			}
		}
		if capabilities.contains(.commands) {
			guidance.append("Use describe on the exact receiver to discover commands. Use invoke with a disclosed signature and explicit arguments. Await required host approval; dispatch is not execution acknowledgment. Never retry an indeterminate command.")
		}
		if !capabilities.isEmpty {
			guidance.append("Once evidence answers the request, respond to the user without another tool call. Seek additional evidence only when needed. Correct invalid arguments using the tool schema; never bypass authorization.")
		}
		return SBJAIInstructions(context: .init(capabilities: capabilities,
			domainInstructions: context.domainInstructions, enablesNaturalConversation: context.enablesNaturalConversation, verbosity: context.verbosity,
			knowledgeGuidance: context.knowledgeGuidance, encodingGuidance: context.encodingGuidance,
			strategyGuidance: guidance.isEmpty ? nil : guidance.joined(separator: "\n"),
			dataDefinition: context.dataDefinition))
	}
}
