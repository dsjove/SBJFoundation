#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadValueTool: Tool {
    let name = SBJAIToolID.readValue.rawValue
    let description = SBJAIToolID.readValue.description
    let includesSchemaInInstructions = SBJAIToolID.readValue.includesSchemaInInstructions
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]

    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.readValue(arguments.keyPath), diagnosticArguments: String(reflecting: arguments.keyPath))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadKeysTool: Tool {
    let name = SBJAIToolID.readKeys.rawValue
    let description = SBJAIToolID.readKeys.description
    let includesSchemaInInstructions = SBJAIToolID.readKeys.includesSchemaInInstructions
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.readKeys(arguments.keyPath), diagnosticArguments: String(reflecting: arguments.keyPath))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadDescriptionTool: Tool {
    let name = SBJAIToolID.readDescription.rawValue
    let description = SBJAIToolID.readDescription.description
    let includesSchemaInInstructions = SBJAIToolID.readDescription.includesSchemaInInstructions
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.readDescription(arguments.keyPath), diagnosticArguments: String(reflecting: arguments.keyPath))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadCollectionStateTool: Tool {
    let includesSchemaInInstructions = SBJAIToolID.readCollectionState.includesSchemaInInstructions
    let name = SBJAIToolID.readCollectionState.rawValue
    let description = SBJAIToolID.readCollectionState.description
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIToolExecutor(context: context, leafMutation: nil, collectionMutation: nil)
            .execute(.readCollectionState(arguments.keyPath), diagnosticArguments: String(reflecting: arguments.keyPath))
    }
}

#endif
