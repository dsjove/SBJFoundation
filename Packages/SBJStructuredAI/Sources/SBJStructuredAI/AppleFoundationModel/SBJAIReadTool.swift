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
    var structuralEncoding: any SBJStructuralEncoding = SBJExpandedKeyPathEncoding()

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.valuePathGuide)
        let keyPath: [String]

    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model, structuralEncoding: structuralEncoding).execute(.read, keyPath: arguments.keyPath)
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
    var structuralEncoding: any SBJStructuralEncoding = SBJExpandedKeyPathEncoding()

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.collectionPathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model, structuralEncoding: structuralEncoding).execute(.keys, keyPath: arguments.keyPath)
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
    var structuralEncoding: any SBJStructuralEncoding = SBJExpandedKeyPathEncoding()

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.descriptionPathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model, structuralEncoding: structuralEncoding).execute(.describe, keyPath: arguments.keyPath)
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadCollectionStateTool: Tool {
    let includesSchemaInInstructions = true
    let name = SBJAIInstructions.readCollectionStateName
    let description = SBJAIInstructions.readCollectionStateDescription
    let snapshot: SBJSemanticReadSnapshot
    var isCurrent: (@MainActor @Sendable () -> Bool)? = nil
    var model: any LanguageModel = SystemLanguageModel.default
    var structuralEncoding: any SBJStructuralEncoding = SBJExpandedKeyPathEncoding()

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAIInstructions.collectionPathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await SBJAIReadExecutor(snapshot: snapshot, isCurrent: isCurrent, model: model, structuralEncoding: structuralEncoding).execute(.count, keyPath: arguments.keyPath)
    }
}

/// Common validation and bounded text output, independent of argument generation.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private struct SBJAIReadExecutor: Sendable {
    let snapshot: SBJSemanticReadSnapshot
    let isCurrent: (@MainActor @Sendable () -> Bool)?
    let model: any LanguageModel
    let structuralEncoding: any SBJStructuralEncoding

    @concurrent
    func execute(_ operation: SBJSemanticReadOperation, keyPath: [String]) async throws -> String {
        try Task.checkCancellation()
        do {
            if let isCurrent, !(await isCurrent()) { return SBJSemanticReadResult.error(SBJAIInstructions.staleToolResult).promptText }
            let result = structuralEncoding.encodeReadResult(try snapshot.modelQuery(operation, stringKeyPath: keyPath))
            let tokens: Int?
            let capacity: Int?
            do {
                tokens = try await model.tokenCount(for: result)
                capacity = try await model.contextCapacity()
            } catch is CancellationError { throw CancellationError() }
            catch {
                try Task.checkCancellation()
                if let isCurrent, !(await isCurrent()) { return SBJSemanticReadResult.error(SBJAIInstructions.staleToolResult).promptText }
                return result
            }
            try Task.checkCancellation()
            if let isCurrent, !(await isCurrent()) { return SBJSemanticReadResult.error(SBJAIInstructions.staleToolResult).promptText }
            if let tokens, let capacity, tokens > max(1, capacity / 10) {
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
