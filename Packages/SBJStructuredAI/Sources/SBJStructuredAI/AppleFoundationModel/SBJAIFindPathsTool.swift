#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIFindPathsTool: Tool {
    let name = SBJAIToolID.findPaths.rawValue
    let description = SBJAIToolID.findPaths.description
    let includesSchemaInInstructions = SBJAIToolID.findPaths.includesSchemaInInstructions
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIToolArgumentGuide.semanticQuery)
        let query: String
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.findPaths(arguments.query), diagnosticArguments: String(reflecting: arguments.query))
    }
}
#endif
