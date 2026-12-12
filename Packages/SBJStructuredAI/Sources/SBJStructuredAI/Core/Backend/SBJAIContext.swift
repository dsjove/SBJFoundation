import Foundation
import SBJStructure

/// Immutable assistant context, constructed at the factory boundary.
@MainActor
struct SBJAIContext<Root> {
    let document: SBJAssistantDocumentAccess<Root>
    let configuration: SBJAIConfiguration
    let backend: any SBJAIBackend
    let modelIsPrepared: Bool
    let callbacks: SBJAICallbacks
    let commands: SBJAICommandExecution?

    func instructions() -> SBJSessionInstructions {
        .init(domain: configuration.domainInstructions, documentName: configuration.documentName,
              encoding: configuration.structure.encoding)
    }
}
