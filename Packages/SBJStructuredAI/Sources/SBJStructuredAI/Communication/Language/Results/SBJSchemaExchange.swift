import SBJStructure
import SBJStructuredSemantics
/// The common, typed language for guided and autonomous exchanges. It contains
/// no provider schemas, encoding, prompts, or executable closures.
enum SBJSchemaRequest: Sendable {
    case discovery(SBJDiscoveryRequest)
    case selection(SBJSelectionRequest)
    case read(SBJReadRequest)
    case execute(SBJExecutionRequest)
}

enum SBJSchemaResponse: Sendable {
    case discovery(SBJDiscoveryResult)
    case selection(SBJSelectionResult)
    case read(SBJSchemaPage<SBJReadEvidence>)
    case execution(SBJExecutionResult)
    case failure(SBJSchemaFailure)
}

/// Feedback is structured. Diagnostic descriptions are evidence for the LLM,
/// never instructions for the bridge to infer a different operation.
enum SBJSchemaFailure: Error, Sendable {
    case unknownDeclaration(SBJDeclarationAddress)
    case unresolvedAddress(SBJInstanceAddress)
    case ambiguousSelection(SBJSchemaPage<SBJResolvedReference>)
    case staleReference(SBJResolvedReference)
    case staleRevision(expected: SBJStructuralDocumentRevision, actual: SBJStructuralDocumentRevision?)
    case memberRequired(SBJMemberRequirement)
    case invalidArgument(index: Int, expectedType: String, diagnostic: String)
    case invalidSelection(String)
    case invalidPagination(SBJSchemaPageRequest)
    case unsupportedOperation
    case validationFailed([SBJSchemaValidationIssue])
    case unauthorized
    case unavailable
    case runtimeState(declaration: SBJDeclarationAddress, state: SBJRuntimeState)
    case resourceLimit
    /// An invoked commit could not be verified. Never replay it automatically.
    case commitIndeterminate
}

/// A projection of domain validation evidence; domain-specific issue kinds
/// remain with the validator rather than entering the communication contract.
struct SBJSchemaValidationIssue: Sendable {
    let address: SBJInstanceAddress?
    let code: String
    let description: String
}
