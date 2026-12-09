import Foundation

/// Common validation and bounded text output, independent of argument generation.
struct SBJAIReadExecutor: Sendable {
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
                tokens = try await context.tokenCount(result)
                capacity = try await context.contextCapacity()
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
