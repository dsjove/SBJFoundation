import Foundation
import SBJStructure

/// Reusable document policy. Model selection and document access belong to the factory.
/// The coordinator captures this value at construction; create a new assistant to change policy.
public struct SBJAIConfiguration {
    public struct Structure {
        public var traversalOptions: SBJTraversalOptions
        public var encoding: any SBJStructuralEncoding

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
        public var strategy: SBJAIReasoningStrategy
        public var semanticMatching: any SBJAISemanticMatchingStrategy

        public init(
            strategy: SBJAIReasoningStrategy = .autonomousTools,
            semanticMatching: any SBJAISemanticMatchingStrategy = SBJAIHybridSemanticMatching.standard
        ) {
            self.strategy = strategy
            self.semanticMatching = semanticMatching
        }
    }

    public var domainInstructions: String
    public var documentName: String
    public var structure: Structure
    public var reasoning: Reasoning

    public init(
        domainInstructions: String,
        documentName: String = "document",
        structure: Structure = .init(),
        reasoning: Reasoning = .init()
    ) {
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

    public var diagnostic: Diagnostic?
    public var displayError: ErrorFormatter

    public init(
        diagnostic: Diagnostic? = nil,
        displayError: @escaping ErrorFormatter = { $0 }
    ) {
        self.diagnostic = diagnostic
        self.displayError = displayError
    }
}
