#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIMutateCollectionTool: Tool {
    let name = SBJAIToolID.mutateCollection.rawValue
    let description = SBJAIToolID.mutateCollection.description
    let includesSchemaInInstructions = SBJAIToolID.mutateCollection.includesSchemaInInstructions
    let context: SBJAIToolContext
    let propose: @MainActor @Sendable (SBJCollectionMutationRequest) async throws -> String

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
        @Guide(description: SBJAIToolArgumentGuide.operation)
        let operation: String
        @Guide(description: SBJAIToolArgumentGuide.member)
        let member: String?
        @Guide(description: SBJAIToolArgumentGuide.position)
        let position: Int?
        @Guide(description: SBJAIToolArgumentGuide.collectionValue)
        let value: String?
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: propose)
            .execute(.mutateCollection(.init(keyPath: arguments.keyPath, operation: arguments.operation,
                                            member: arguments.member, position: arguments.position, value: arguments.value)),
                     diagnosticArguments: String(reflecting: arguments))
    }
}
#endif
