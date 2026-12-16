/// Instruction contribution for the canonical path contract. Native tool
/// projections supply their own names and argument guides independently.
struct SBJPathCommunicationInstructions {
    static let revision = 8
    struct Context {
        let capabilities: SBJAIInstructions.Capabilities
        let communication: SBJAICommunication
        let tooling: SBJAIToolingStrategy
        let domainInstructions: String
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
            guidance.append("For an application target, resolve its approximate explicit keys; refine ranked candidates using unmatched and unrecognized keys. A grouped candidate is not one address. In candidate paths, a list selects one key and a map selects one key followed by its dependent subpath. Describe a concrete resolved path to obtain declared meaning. An empty exact path denotes the root.")
        }
        if capabilities.contains(.staticDiscovery) {
            guidance.append("Tool path components are objects containing exactly one key (literal string) or ordinal (one-based integer). Evidence displays literal strings and ordinal objects; convert each literal string to a key object. Never treat a grouped alternative as an exact path.")
        }
        if capabilities.contains(.runtimeSelection) || capabilities.contains(.runtimeReads) {
            guidance.append("Use exact literal keys and one-based ordinal components; a numeric name is not an ordinal. Refresh stale evidence. An ordered collection read establishes immediate ordinal positions. Never silently substitute a different address.")
        }
        if capabilities.contains(.runtimeReads) {
            guidance.append("Read actual information at an exact resolved path; static descriptions are not current values.")
        }
        if capabilities.contains(.mutations) {
            guidance.append("Value operands use kind and value strings. null uses an empty value; bool uses true/false; date uses Unix seconds; data uses base64. Composite value strings are JSON: array=[operand], object=[{name,value}], dictionary=[{key,value}], enumeration={caseName,payload} where payload is an array of named operands. An omitted insertion value requests the declared default. Destination is an object with kind and an ordinal only for kind ordinal. For move, path identifies the collection and member identifies one immediate key or ordinal. For remove, supply the collection path and member to remove one member; omit member only to clear an entire collection or optional. Never split changes requiring atomicity across independent calls.")
            switch context.tooling {
            case .specialized: guidance.append("Each write, remove, insert or move call is its own transaction. A compound transaction is not available in this strategy; do not split an atomic request into separate commits.")
            case .consolidated: guidance.append("Submit all related transformations in the operations array of transform; write, remove, insert and move are its operation discriminators.")
            case .hybrid: guidance.append("Use write for one assignment and ownership for a batch of remove, insert or move operations. A mixed assignment/ownership transaction is not available; do not split an atomic request into separate commits.")
            }
            guidance.append("Propose typed write, remove, insert or ordinal movement. Insert at first, last or an ordinal; move up, down, first, last or to a final ordinal. Related operations requiring atomic validity must be submitted as one transaction when the available tool supports it. Each operation addresses the state produced by preceding operations. Await host review when required; never retry an indeterminate outcome.")
        }
        if !capabilities.isEmpty {
            switch context.communication {
            case .autonomous: guidance.append("Use the available tools directly for required Source communication; do not narrate planned calls.")
            case .guided: guidance.append("Choose one available tool operation or one User response.")
            }
        }
        let example = context.includesExamples && capabilities.contains(.staticDiscovery)
            ? "Illustration only: for an unfamiliar name, resolve its approximate keys, then describe a selected exact path."
            : nil
        return SBJAIInstructions(context: .init(capabilities: capabilities,
            domainInstructions: context.domainInstructions, verbosity: context.verbosity,
            knowledgeGuidance: context.knowledgeGuidance, encodingGuidance: context.encodingGuidance,
            strategyGuidance: guidance.isEmpty ? nil : guidance.joined(separator: "\n"),
            examples: example, dataDefinition: context.dataDefinition))
    }
}
