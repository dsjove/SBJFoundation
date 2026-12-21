/// Instruction contribution for the canonical path contract. Native tool
/// projections supply their own names and argument guides independently.
/// Keep coordination here, not the parameter schema or purpose descriptions.
/// Apple's prompt-design guidance favors focused tasks and a small number of
/// useful examples; test the complete dialogue, not a single lucky response.
/// https://developer.apple.com/videos/play/wwdc2025/248/
struct SBJPathCommunicationInstructions {
	static let revision = 14
	struct Context {
		let capabilities: SBJAIInstructions.Capabilities
		let communication: SBJAICommunication
		let tooling: SBJAIToolingStrategy
		let domainInstructions: String
		let enablesNaturalConversation: Bool
		let verbosity: SBJAIVerbosity
		let knowledgeGuidance: String?
		let encodingGuidance: String?
		let dataDefinition: String?
		let includesExamples: Bool
	}

	private let context: Context

	init(context: Context) { self.context = context }

	var instructions: SBJAIInstructions {
		let capabilities = context.capabilities.intersection([.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations])
		var guidance: [String] = []
		if capabilities.contains(.staticDiscovery) {
			let vocabulary = context.dataDefinition == nil ? "" : ", DataDefinition"
			guidance.append("For an application target, translate the User’s terms into known keys using inherent knowledge\(vocabulary). Use resolve for candidate paths, describe for nomenclature and child keys. Refine unmatched or unrecognized keys using evidence; call resolve with a single key when useful.")
			guidance.append("Weight measures structural correspondence. Resolved indicates addressability, not intent or full matching. Incomplete results do not prove absence. A grouped path is not a resolved key path: a list selects one key; a map selects one key followed by its dependent subpath.")
			guidance.append("Select an unambiguous path matching the User’s intent; do not pick solely by weight. An empty path addresses the root. Convert evidence keys and ordinals into exact tool arguments.")
		}
		if capabilities.contains(.runtimeSelection) || capabilities.contains(.runtimeReads) {
			guidance.append("Refresh stale key paths. Numeric keys are not ordinals.")
		}
		if capabilities.contains(.staticDiscovery) && !capabilities.contains(.runtimeReads) {
			guidance.append("For an application resolution request, report the selected path or remaining ambiguity. Current values and changes are unavailable.")
		}
		if capabilities.contains(.runtimeReads) {
			guidance.append("Use read only when current values are needed. An ordered collection read discloses immediate ordinals.")
		}
		if capabilities.contains(.mutations) {
			// The carrier uses strings even for composite values; this grammar
			// is not expressed in the native schema or argument guides.
			guidance.append("Typed value: kind and value strings. null: empty value; bool: true/false; date: Unix seconds; data: base64. Composite value strings use JSON: array=[operand], object=[{name,value}], dictionary=[{key,value}], enumeration={caseName,payload}; payload is an array of named operands. Omit insertion value for declared default. Destination requires ordinal only for kind ordinal. Remove without member clears a collection or optional.")
			switch context.tooling {
			case .specialized:
				guidance.append("Each write, insert, remove or move is an independent transaction. Do not split atomic changes.")
			case .consolidated:
				guidance.append("Use transform for atomic changes; each operation addresses the preceding operation's resulting state.")
			case .hybrid:
				guidance.append("Use write for one assignment and ownership for atomic collection changes. Each ownership operation addresses the preceding state. Do not split mixed atomic changes.")
			}
			guidance.append("Await required host approval. Conversation is not approval; a proposal is not a commit. Never retry an indeterminate outcome.")
		}
		if !capabilities.isEmpty {
			switch context.communication {
			case .autonomous: guidance.append("When a tool is needed, call it directly without narrating planned calls.")
			case .guided: guidance.append("Choose one User response or one necessary tool.")
			}
		}
		let example = context.includesExamples && capabilities.contains(.staticDiscovery)
			? "Illustration: resolve unfamiliar approximate keys, then describe a selected resolved key path."
			: nil
		return SBJAIInstructions(context: .init(capabilities: capabilities,
			domainInstructions: context.domainInstructions, enablesNaturalConversation: context.enablesNaturalConversation, verbosity: context.verbosity,
			knowledgeGuidance: context.knowledgeGuidance, encodingGuidance: context.encodingGuidance,
			strategyGuidance: guidance.isEmpty ? nil : guidance.joined(separator: "\n"),
			examples: example, dataDefinition: context.dataDefinition))
	}
}
