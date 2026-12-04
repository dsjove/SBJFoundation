#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadValueTool: Tool {
    let name = "readValue"
    let description = "Read a document value. " + "Read current values only through this tool. The value field contains data; status unset, inactive, missing or empty describes availability." + " " + SBJAINativeToolGuidance.memberNegotiation
    let includesSchemaInInstructions = true
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]

    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await context.trace.record(name: name, arguments: String(reflecting: arguments.keyPath)) {
            try await SBJAIReadExecutor(context: context).execute(.read, keyPath: arguments.keyPath)
        }
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadKeysTool: Tool {
    let name = "readKeys"
    let description = "List collection member keys. " + "List keys before selecting an unknown collection member. Use the returned key, not its title. @n is a one-based array ordinal. Content selectors: where content has:text or where content is:text; unique match only. Copy literal: keys unchanged." + " " + SBJAINativeToolGuidance.memberNegotiation
    let includesSchemaInInstructions = true
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await context.trace.record(name: name, arguments: String(reflecting: arguments.keyPath)) {
            try await SBJAIReadExecutor(context: context).execute(.keys, keyPath: arguments.keyPath)
        }
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadDescriptionTool: Tool {
    let name = "readDescription"
    let description = "Read field meaning, type, constraints and choices. * can select declared member metadata without selecting an instance."
    let includesSchemaInInstructions = true
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await context.trace.record(name: name, arguments: String(reflecting: arguments.keyPath)) {
            try await SBJAIReadExecutor(context: context).execute(.describe, keyPath: arguments.keyPath)
        }
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadCollectionStateTool: Tool {
    let includesSchemaInInstructions = true
    let name = "readCollectionState"
    let description = "Read collection count, member count, or optional presence and state. " + SBJAINativeToolGuidance.memberNegotiation
    let context: SBJAIToolContext

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await context.trace.record(name: name, arguments: String(reflecting: arguments.keyPath)) {
            try await SBJAIReadExecutor(context: context).execute(.count, keyPath: arguments.keyPath)
        }
    }
}

/// Common validation and bounded text output, independent of argument generation.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private struct SBJAIReadExecutor: Sendable {
    let context: SBJAIToolContext

    @concurrent
    func execute(_ operation: SBJSemanticReadOperation, keyPath: [String]) async throws -> String {
        try Task.checkCancellation()
        do {
            if !(await context.isCurrent()) { return context.structuralEncoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
            let result = context.structuralEncoding.encodeReadResult(try context.snapshot.modelQuery(operation, stringKeyPath: keyPath))
            let tokens: Int?
            let capacity: Int?
            do {
                tokens = try await context.model.tokenCount(for: result)
                capacity = try await context.model.contextCapacity()
            } catch is CancellationError { throw CancellationError() }
            catch {
                try Task.checkCancellation()
                if !(await context.isCurrent()) { return context.structuralEncoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
                return result
            }
            try Task.checkCancellation()
            if !(await context.isCurrent()) { return context.structuralEncoding.encodeReadResult(.error(SBJAINativeToolGuidance.staleToolResult)) }
            if let tokens, let capacity, tokens > max(1, capacity / 10) {
                return context.structuralEncoding.encodeReadResult(.error(SBJAINativeToolGuidance.resultTooLarge))
            }
            return result
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return context.structuralEncoding.encodeReadResult(.error(error.localizedDescription))
        }
    }
}
#endif
