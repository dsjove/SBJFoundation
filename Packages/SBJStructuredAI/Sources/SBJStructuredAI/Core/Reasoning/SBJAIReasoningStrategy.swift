/// Choose the orchestration policy independently of the model. Selection is immutable
/// for one assistant; create a new assistant to switch strategies.
/// Architecture: Communication policy changes the exchange mechanism, never the
/// ownership of linguistic reasoning or deterministic execution.
public enum SBJAIReasoningStrategy {
    case autonomousTools
    /// Use the selected backend's guided capability; never silently fall back.
    case guided
    /// Inject a provider-independent guided implementation explicitly.
    case customGuided(any SBJAIGuidedReasoning)
}

/// Guided generation and answer synthesis are separate from document execution.
/// Architecture: AI owns interpretation and synthesis. Guided communication does
/// not authorize the bridge to emulate language understanding or reinterpret
/// free-form content.
@MainActor
public protocol SBJAIGuidedReasoning: SBJAIInterpretationStrategy {
    func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String]) async throws -> String
    /// The coordinator supplies reference-only history and an empty generated purpose for fresh document reads.
    func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String], conversation: SBJAIGuidedConversation) async throws -> String
}

extension SBJAIGuidedReasoning {
    /// Preserve source compatibility for existing custom strategies.
    public func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String], conversation: SBJAIGuidedConversation) async throws -> String {
        try await synthesize(expression: expression, domain: domain, evidence: evidence, purpose: purpose, path: path)
    }
}

/// Optional capability, so existing backend conformers need not change.
@MainActor
public protocol SBJAIGuidedReasoningBackend: SBJAIBackend {
    func makeGuidedReasoning() -> any SBJAIGuidedReasoning
}

@MainActor
extension SBJAIReasoningStrategy {
    var usesGuidedReasoning: Bool {
        switch self {
        case .autonomousTools: false
        case .guided, .customGuided: true
        }
    }

    func resolve(using backend: any SBJAIBackend) -> (any SBJAIGuidedReasoning)? {
        switch self {
        case .autonomousTools: nil
        case .guided: (backend as? any SBJAIGuidedReasoningBackend)?.makeGuidedReasoning()
        case .customGuided(let strategy): strategy
        }
    }
}
