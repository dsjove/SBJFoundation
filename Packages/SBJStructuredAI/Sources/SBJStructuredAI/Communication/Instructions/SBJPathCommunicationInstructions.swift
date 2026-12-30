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
	static let revision = 45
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
		// Keep the next-tool decision together, before the result glossary.
		let tools = SBJPathTool.available(capabilities: capabilities, prospective: context.prospectiveAutomatic)
		var guidance: [String] = []
		if tools.contains(.resolve) {
			guidance.append("Resolve related keys together in one request. Retry resolve if noMatch or partialMatch leaves the target unclear. Try different word forms or synonyms for unmatched or unrecognized keys.")
		}
		if tools.contains(.write) {
			guidance.append("To set a value, use write at the intended exactAddress with valueWritable=true. Write validates the assignment without a read or describe.")
		}
		if tools.contains(.describe) {
			guidance.append("Use describe for missing meaning or child names, not to confirm a resolved path.")
		}
		if tools.contains(.read) {
			guidance.append("Use read only for a needed current value, such as a question or relative change. Read also returns immediate member names.")
		}
		if capabilities.contains(.staticDiscovery) {
			guidance.append("fullMatch means all supplied keys matched. complete=false means more matches may exist. If a complete result has just one candidate and it is exactAddress, there is one match at that coverage.")
			guidance.append("Use exactAddress paths. groupedAddresses are choices, not exact paths. Refine with distinguishing keys or ask the user to choose.")
			guidance.append("Copy exact paths. Each path selects one thing. [] is the root. String keys are literal; integer positions start at 1.")
			guidance.append("Append a unique key from a complete member list. Use positions only in a complete list with ordered=true.")
			guidance.append("hasValue=true means a direct value exists. valueType and valueSummary describe it. valueWritable=true marks assignment support.")
		}
		if capabilities.contains(.runtimeSelection) || capabilities.contains(.runtimeReads) {
			guidance.append("Resolve stale paths again.")
		}
		if capabilities.contains(.staticDiscovery) && !capabilities.contains(.runtimeReads) {
			guidance.append("Report paths or unresolved choices. Current values and changes are unavailable.")
		}
		if capabilities.contains(.mutations) || capabilities.contains(.commands) {
			guidance.append("Supply the value itself, not a read tag. Use numbers for ordinary numeric values, exact strings for precision, null for absence. Create requested values as strings matching valueFormat when present.")
		}
		if capabilities.contains(.mutations) {
			if context.prospectiveAutomatic {
				guidance.append("Applied means the setter returned, not physical feedback. Acknowledge completed assignments without a verification read unless requested.")
			} else {
				guidance.append(capabilities.contains(.commands)
					? "Use transform to set values or edit collections as one ordered change. Each step uses paths after earlier edits."
					: "Use transform for collection edits or several changes together. Each step uses paths after earlier edits.")
			}
		}
		if capabilities.contains(.commands) {
			guidance.append("Use describe to find a command on its receiver. Use invoke with the exact signature and arguments. Dispatch does not confirm execution.")
		}
		if (capabilities.contains(.mutations) && !context.prospectiveAutomatic) || capabilities.contains(.commands) {
			guidance.append("awaitingReview means proposed, not executed. Tell the user to review the proposal in the app. Conversation is not host approval. Report completion only after successful execution.")
		}
		if capabilities.contains(.mutations) || capabilities.contains(.commands) {
			guidance.append("Never retry an indeterminate outcome.")
		}
		if !capabilities.isEmpty {
			guidance.append("Answer when you have enough evidence. Correct invalid arguments using the tool schema. Respect authorization.")
		}
		return SBJAIInstructions(context: .init(capabilities: capabilities,
			domainInstructions: context.domainInstructions, enablesNaturalConversation: context.enablesNaturalConversation, verbosity: context.verbosity,
			knowledgeGuidance: context.knowledgeGuidance, encodingGuidance: context.encodingGuidance,
			strategyGuidance: guidance.isEmpty ? nil : guidance.joined(separator: "\n"),
			dataDefinition: context.dataDefinition))
	}
}
