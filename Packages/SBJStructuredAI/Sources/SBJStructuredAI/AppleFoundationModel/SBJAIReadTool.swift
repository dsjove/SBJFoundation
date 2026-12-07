#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIReadValueTool: Tool {
    let name = "readValue"
    let description = "Read a current value. Status is not a value."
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
    let description = """
        List collection member keys.
        Copy returned keys unchanged, including literal: keys.
        @n selects a one-based array member.
        where content has:text or where content is:text selects a unique member.
        """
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
    let description = "Read field metadata; * selects array or dictionary member metadata without a live member."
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
    let description = "Read collection count, member count, or optional state."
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
