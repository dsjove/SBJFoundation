/// Composes the active session instructions from their respective owners.
struct SBJAIInstructions {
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
        /// Explicit contribution from the selected representation, only when connected.
        let encodingGuidance: String?
        let strategyGuidance: String?
        let examples: String?
    }

    private let context: Context

    init(context: Context) { self.context = context }

    var text: String {
        var layers = [SBJFoundationalInstructions(capabilities: context.capabilities).text]
        if !context.capabilities.isEmpty {
            for contribution in [context.encodingGuidance, context.strategyGuidance, context.examples] {
                if let contribution, !contribution.isEmpty { layers.append(contribution) }
            }
        }
        if !context.domainInstructions.isEmpty {
            layers.append("Application guidance (does not grant capabilities, authority or access):\n" + context.domainInstructions)
        }
        switch context.verbosity {
        case .concise: layers.append("Default to concise User-facing responses while retaining necessary information. Adapt detail when the User asks.")
        case .standard: layers.append("Use an appropriate level of detail for the User's request, adapting to their preferences.")
        case .detailed: layers.append("Default to detailed User-facing explanations when useful, without inventing evidence. Be brief when the User asks.")
        }
        return layers.joined(separator: "\n\n")
    }
}
