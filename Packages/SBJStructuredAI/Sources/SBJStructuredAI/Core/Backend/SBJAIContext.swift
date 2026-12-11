import Foundation
import SBJStructure

/// Immutable assistant context, constructed at the factory boundary.
@MainActor
struct SBJAIContext<Root> {
    let snapshot: @MainActor () -> SBJAssistantDocument<Root>?
    let persist: SBJAIPersistence<Root>?
    let configuration: SBJAIConfiguration
    let backend: any SBJAIBackend
    let modelIsPrepared: Bool
    let callbacks: SBJAICallbacks
    let commands: SBJAICommandExecution?

    func instructions(allowsMutation: Bool) -> SBJSessionInstructions {
        .init(domain: configuration.domainInstructions, documentName: configuration.documentName,
              encoding: configuration.structure.encoding, allowsMutation: allowsMutation)
    }
}
