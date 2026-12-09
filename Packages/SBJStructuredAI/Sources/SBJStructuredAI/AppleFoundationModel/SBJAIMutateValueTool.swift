#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIMutateValueTool: Tool {
    let name = SBJAIToolID.mutateValue.rawValue
    let description = SBJAIToolID.mutateValue.description
    let includesSchemaInInstructions = SBJAIToolID.mutateValue.includesSchemaInInstructions
    let context: SBJAIToolContext
    let propose: @MainActor @Sendable ([String], String) async throws -> String

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
        @Guide(description: SBJAIToolArgumentGuide.leafValue)
        let value: String
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: propose, collectionMutation: nil)
            .execute(.mutateValue(arguments.keyPath, arguments.value), diagnosticArguments: String(reflecting: arguments))
    }
}
#endif
