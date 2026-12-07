#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import SBJStructure

/// Immutable assistant configuration, constructed at the factory boundary.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAIContext<Root> {
    let snapshot: @MainActor () -> SBJAssistantDocument<Root>?
    let persist: SBJAssistantTransaction<Root>.Persist?
    let domainInstructions: String
    let documentName: String
    let model: any LanguageModel
    let modelIsPrepared: Bool
    let modelAvailability: @MainActor () -> SBJAssistantState
    let traversalOptions: SBJTraversalOptions
    let structuralEncoding: any SBJStructuralEncoding
    let diagnostic: (@MainActor (SBJAssistantDiagnostic, UUID, Int) -> Void)?
    let displayError: @MainActor (String) -> String

    func instructions(allowsMutation: Bool) -> SBJSessionInstructions {
        .init(domain: domainInstructions, documentName: documentName, encoding: structuralEncoding, allowsMutation: allowsMutation)
    }

    func toolContext(snapshot: SBJSemanticReadSnapshot, isCurrent: @escaping @MainActor @Sendable () -> Bool, trace: SBJAIToolTrace) -> SBJAIToolContext {
        .init(snapshot: snapshot, isCurrent: isCurrent, model: model, structuralEncoding: structuralEncoding, trace: trace)
    }
}

/// Frozen semantic input and validity check shared by the tools registered for one session.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIToolContext: Sendable {
    let snapshot: SBJSemanticReadSnapshot
    let isCurrent: @MainActor @Sendable () -> Bool
    let model: any LanguageModel
    let structuralEncoding: any SBJStructuralEncoding
    let trace: SBJAIToolTrace
}
#endif
