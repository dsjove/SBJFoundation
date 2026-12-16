/// Composes the active session instructions from their respective owners.
struct SBJAIInstructions {
    /// Revision of the built-in instruction contract, not the provider model.
    /// Increment when any built-in instruction contribution changes.
    static let revision = 5

    struct Capabilities: OptionSet, Sendable {
        let rawValue: Int
        static let staticDiscovery = Self(rawValue: 1 << 0)
        static let runtimeSelection = Self(rawValue: 1 << 1)
        static let runtimeReads = Self(rawValue: 1 << 2)
        static let calculations = Self(rawValue: 1 << 3)
        static let mutations = Self(rawValue: 1 << 4)
        static let commands = Self(rawValue: 1 << 5)
    }

    struct Context {
        let capabilities: Capabilities
        let domainInstructions: String
        let verbosity: SBJAIVerbosity
        let knowledgeGuidance: String?
        /// Explicit contribution from the selected representation, only when connected.
        let encodingGuidance: String?
        let strategyGuidance: String?
        let examples: String?
        let dataDefinition: String?
    }

    private let context: Context
    private let foundation: String?

    init(context: Context) { self.context = context; foundation = nil }

    init(context: Context, foundation: String) { self.context = context; self.foundation = foundation }

    var contributions: [(name: String, text: String)] {
        var layers = [(name: "foundationalInstruction", text: foundation ?? SBJFoundationalInstructions(capabilities: context.capabilities).text)]
        if !context.domainInstructions.isEmpty {
            layers.append(("applicationInstruction", "Application guidance (not authority):\n" + context.domainInstructions))
        }
        if !context.capabilities.isEmpty {
            for (name, contribution) in [("knowledgeIntegrationInstruction", context.knowledgeGuidance),
                                         ("dataDefinitionInstruction", context.dataDefinition),
                                         ("encodingInstruction", context.encodingGuidance),
                                         ("communicationInstruction", context.strategyGuidance),
                                         ("exampleInstruction", context.examples)] {
                if let contribution, !contribution.isEmpty { layers.append((name, contribution)) }
            }
        }
        let verbosity: String
        switch context.verbosity {
        case .concise: verbosity = "Be concise unless the User requests detail."
        case .standard: verbosity = "Match detail to the User’s request."
        case .detailed: verbosity = "Give useful detail unless the User requests brevity."
        }
        layers.append(("verbosityInstruction", verbosity))
        return layers
    }

    var text: String { contributions.map(\.text).joined(separator: "\n\n") }
}
