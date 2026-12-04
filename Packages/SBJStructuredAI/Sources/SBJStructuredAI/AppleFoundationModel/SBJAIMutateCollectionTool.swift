#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIMutateCollectionTool: Tool {
    let name = "mutateCollection"
    let description = "Count or propose a collection edit. Omit value to create a default member. " + SBJAINativeToolGuidance.mutationProcedure + " " + SBJAINativeToolGuidance.memberNegotiation
    let includesSchemaInInstructions = true
    let context: SBJAIToolContext
    let propose: @MainActor @Sendable (SBJCollectionMutationRequest) async throws -> String

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
        @Guide(description: "count (optional presence), countMembers (contents), add, insert, remove, replace, move, duplicate, clear, put (dictionary), set/clearOptional (optional wrapper).")
        let operation: String
        @Guide(description: "Existing collection member key, @ordinal or content selector; raw new dictionary key for add/put; @1 for existing optional.")
        let member: String?
        @Guide(description: "One-based insertion or final move position.")
        let position: Int?
        @Guide(description: "Scalar text. Omit for default initialization; edit fields in later turns.")
        let value: String?
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await context.trace.record(name: name, arguments: String(reflecting: arguments)) {
            try Task.checkCancellation()
            do {
                return try await propose(.init(keyPath: arguments.keyPath, operation: arguments.operation,
                                               member: arguments.member, position: arguments.position, value: arguments.value))
            } catch SBJLeafMutationError.resolution(let result) { return context.structuralEncoding.encodeReadResult(result) }
            catch is CancellationError { throw CancellationError() }
            catch { return context.structuralEncoding.encodeReadResult(.error(error.localizedDescription)) }
        }
    }
}
#endif
