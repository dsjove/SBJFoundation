import Foundation
import SBJStructure

/// Immutable assistant policy, including language-model/provider selection.
/// Live document access and persistence remain at the factory boundary.
/// The coordinator captures this value at construction; create a new assistant to change policy.
public struct SBJAIConfiguration {
    public struct Structure {
        public let traversalOptions: SBJTraversalOptions
        public let encoding: any SBJStructuralEncoding

        public init(
            traversalOptions: SBJTraversalOptions = .all,
            encoding: any SBJStructuralEncoding = SBJJSONSchemaStructuralEncoding()
        ) {
            self.traversalOptions = traversalOptions
            self.encoding = encoding
        }
    }

    /// Semantic matching and orchestration remain independently selectable for any model.
    public struct Reasoning {
        public let strategy: SBJAIReasoningStrategy
        public let semanticMatching: any SBJAISemanticMatchingStrategy
        public let methodAuthorization: SBJAIMethodAuthorization

        public init(
            strategy: SBJAIReasoningStrategy = .autonomousTools,
            semanticMatching: any SBJAISemanticMatchingStrategy = SBJAIHybridSemanticMatching.standard,
            methodAuthorization: @escaping SBJAIMethodAuthorization = { _, _ in false }
        ) {
            self.strategy = strategy
            self.semanticMatching = semanticMatching
            self.methodAuthorization = methodAuthorization
        }
    }

    /// Host policy independent of the selected provider.
    public let isEnabled: Bool
    public let languageModel: SBJLanguageModelSelection
    public let domainInstructions: String
    public let documentName: String
    public let structure: Structure
    public let reasoning: Reasoning

    public init(
        languageModel: SBJLanguageModelSelection = .system,
        isEnabled: Bool = true,
        domainInstructions: String,
        documentName: String = "document",
        structure: Structure = .init(),
        reasoning: Reasoning = .init()
    ) {
        self.isEnabled = isEnabled
        self.languageModel = languageModel
        self.domainInstructions = domainInstructions
        self.documentName = documentName
        self.structure = structure
        self.reasoning = reasoning
    }
}

/// A reviewed edit is persisted only after validating the expected document identity and revision.
public typealias SBJAIPersistence<Root> = @MainActor (
    Root, String, Int, @escaping @MainActor (Result<Void, Error>) -> Void
) -> Void

/// Optional host integrations, separate from model policy and the document's persistence contract.
public struct SBJAICallbacks {
    public typealias Diagnostic = @MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void
    public typealias ErrorFormatter = @MainActor (String) -> String

    public let diagnostic: Diagnostic?
    public let displayError: ErrorFormatter

    public init(
        diagnostic: Diagnostic? = nil,
        displayError: @escaping ErrorFormatter = { $0 }
    ) {
        self.diagnostic = diagnostic
        self.displayError = displayError
    }
}
