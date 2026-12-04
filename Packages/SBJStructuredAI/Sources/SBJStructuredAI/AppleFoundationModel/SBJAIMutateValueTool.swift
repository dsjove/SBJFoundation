#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJAIMutateValueTool: Tool {
    let name = "mutateValue"
    let description = "Replace one leaf after user approval. " + SBJAINativeToolGuidance.mutationProcedure + " " + SBJAINativeToolGuidance.memberNegotiation
    let includesSchemaInInstructions = true
    let context: SBJAIToolContext
    let propose: @MainActor @Sendable ([String], String) async throws -> String

    @Generable
    struct Arguments: Sendable {
        @Guide(description: SBJAINativeToolGuidance.nativePathGuide)
        let keyPath: [String]
        @Guide(description: "New value as text; enum case name; measurement amount in its current unit.")
        let value: String
    }

    @concurrent
    func call(arguments: Arguments) async throws -> String {
        try await context.trace.record(name: name, arguments: String(reflecting: arguments)) {
            try Task.checkCancellation()
            do { return try await propose(arguments.keyPath, arguments.value) }
            catch SBJLeafMutationError.resolution(let result) { return context.structuralEncoding.encodeReadResult(result) }
            catch is CancellationError { throw CancellationError() }
            catch { return context.structuralEncoding.encodeReadResult(.error(error.localizedDescription)) }
        }
    }
}
#endif
