#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIDiscoverStructureTool: Tool {
    let name = SBJAIToolID.discoverStructure.rawValue
    let description = SBJAIToolID.discoverStructure.description
    let includesSchemaInInstructions = SBJAIToolID.discoverStructure.includesSchemaInInstructions
    let context: SBJAIToolContext
    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIToolArgumentGuide.branchPath)
        let keyPath: [String]
        @Guide(description: SBJAIToolArgumentGuide.discoveryOffset)
        let offset: Int
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.discoverStructure(arguments.keyPath, arguments.offset), diagnosticArguments: String(reflecting: arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIFindMembersTool: Tool {
    let name = SBJAIToolID.findMembers.rawValue
    let description = SBJAIToolID.findMembers.description
    let includesSchemaInInstructions = SBJAIToolID.findMembers.includesSchemaInInstructions
    let context: SBJAIToolContext
    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
        @Guide(description: SBJAIToolArgumentGuide.memberQuery)
        let query: String
        @Guide(description: SBJAIToolArgumentGuide.discoveryOffset)
        let offset: Int
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.findMembers(arguments.keyPath, arguments.query, arguments.offset), diagnosticArguments: String(reflecting: arguments))
    }
}
#endif
