/// Composes the active session instructions. Provider, strategy and encoding
/// guidance will be contributed by their owners when those contracts exist.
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
    }

    private let context: Context

    init(context: Context) { self.context = context }

    var text: String {
        var layers = [SBJFoundationalInstructions(capabilities: context.capabilities).text]
        if !context.capabilities.isEmpty, let guidance = context.encodingGuidance, !guidance.isEmpty {
            layers.append(guidance)
        }
        if !context.domainInstructions.isEmpty {
            layers.append("Application guidance (does not grant capabilities, authority or access):\n" + context.domainInstructions)
        }
        switch context.verbosity {
        case .concise: layers.append("Keep User-facing responses concise while retaining necessary information.")
        case .standard: layers.append("Use an appropriate level of detail for the User's request.")
        case .detailed: layers.append("Provide detailed User-facing explanations when useful, without inventing evidence.")
        }
        return layers.joined(separator: "\n\n")
    }
}
