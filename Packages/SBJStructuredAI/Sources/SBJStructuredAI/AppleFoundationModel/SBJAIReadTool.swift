#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadValueTool: Tool {
    let name = SBJAIInstructions.readValueName
    let description = SBJAIInstructions.readValueDescription
    let snapshot: SBJSemanticReadSnapshot
    let includesSchemaInInstructions = true
    var isCurrent: (@MainActor @Sendable () -> Bool)? = nil
    var model: any LanguageModel = SystemLanguageModel.default

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.valuePathGuide)
        let keyPath: [String]

    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model).execute(.read, keyPath: arguments.keyPath)
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadKeysTool: Tool {
    let name = SBJAIInstructions.readKeysName
    let description = SBJAIInstructions.readKeysDescription
    let snapshot: SBJSemanticReadSnapshot
    let includesSchemaInInstructions = true
    var isCurrent: (@MainActor @Sendable () -> Bool)? = nil
    var model: any LanguageModel = SystemLanguageModel.default

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.collectionPathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model).execute(.keys, keyPath: arguments.keyPath)
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadDescriptionTool: Tool {
    let name = SBJAIInstructions.readDescriptionName
    let description = SBJAIInstructions.readDescriptionDescription
    let snapshot: SBJSemanticReadSnapshot
    let includesSchemaInInstructions = true
    var isCurrent: (@MainActor @Sendable () -> Bool)? = nil
    var model: any LanguageModel = SystemLanguageModel.default

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.descriptionPathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model).execute(.describe, keyPath: arguments.keyPath)
    }
}

/// Common validation and bounded YAML text output, independent of argument generation.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private struct SBJAIReadExecutor: Sendable {
    let snapshot: SBJSemanticReadSnapshot
    let isCurrent: (@MainActor @Sendable () -> Bool)?
    let model: any LanguageModel

    @concurrent
    func execute(_ operation: SBJSemanticReadOperation, keyPath: [String]) async throws -> String {
        try Task.checkCancellation()
        do {
            if let isCurrent, !(await isCurrent()) { return SBJSemanticReadResult.error(SBJAIInstructions.staleToolResult).promptText }
            let result = try snapshot.modelQuery(operation, stringKeyPath: snapshot.relativeToolPath(keyPath)).promptText
            let tokens: Int?
            do {
                tokens = try await SystemLanguageModel.default.tokenCount(for: result)
            } catch is CancellationError { throw CancellationError() } catch { tokens = nil }
            try Task.checkCancellation()
            if let isCurrent, !(await isCurrent()) { return SBJSemanticReadResult.error(SBJAIInstructions.staleToolResult).promptText }
            let capacity: Int
            if let cloud = model as? PrivateCloudComputeLanguageModel {
                capacity = try await cloud.contextSize
            } else {
                capacity = SystemLanguageModel.default.contextSize
            }
            if let tokens, tokens > max(1, capacity / 10) {
                return SBJSemanticReadResult.error(SBJAIInstructions.resultTooLarge).promptText
            }
            return result
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return SBJSemanticReadResult.error(error.localizedDescription).promptText
        }
    }
}
#endif
