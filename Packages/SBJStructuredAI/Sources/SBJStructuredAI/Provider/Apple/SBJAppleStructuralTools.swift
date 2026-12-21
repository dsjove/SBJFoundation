#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

/// Bridges callbacks belonging to the active provider response to typed dispatch.
/// Foundation Models can invoke tools repeatedly and concurrently. Main-actor
/// isolation does not prevent reentrancy across await; the bridge currently
/// rejects overlapping execution to protect turn accounting and transaction
/// ordering. Do not assume the native model will issue only one call at a time.
/// https://developer.apple.com/documentation/foundationmodels/tool
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
final class SBJNativeToolRelay {
    private var active: (id: UUID, handler: SBJAIExecuteTool, observe: @MainActor (SBJAIProviderObservation) -> Void)?
    func begin(_ handler: @escaping SBJAIExecuteTool, observe: @escaping @MainActor (SBJAIProviderObservation) -> Void) -> UUID {
        let id = UUID()
        active = (id, handler, observe)
        return id
    }
    func end(_ id: UUID) { if active?.id == id { active = nil } }
    func execute(name: String, arguments: Data) async throws -> String {
        try Task.checkCancellation()
        guard let active else { throw SBJAIError.unsupportedModelInput }
        let callID = UUID().uuidString
        active.observe(.lifecycle("Native tool callback entered: \(name); call ID: \(callID)"))
        let result = try await active.handler(.init(id: callID, name: name, arguments: arguments))
        try Task.checkCancellation()
        guard self.active?.id == active.id else { throw CancellationError() }
        active.observe(.lifecycle("Native relay returning tool evidence: \(name); call ID: \(callID)"))
        return result
    }

    func callbackReturning(name: String) throws {
        try Task.checkCancellation()
        guard let active else { throw CancellationError() }
        active.observe(.lifecycle("Native tool callback returning: \(name)."))
    }
}

// Native types mirror the neutral JSON contract. Generable validates shape;
// the bridge validates discriminators, exact addresses, selection and authority.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeScalar: Encodable, Sendable {
    @Guide(description: "Literal value kind", .anyOf(SBJWireScalar.Kind.allCases.map(\.rawValue)))
    let kind: String
    @Guide(description: "Literal string value; composite kinds contain JSON as described in instructions")
    let value: String
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
func SBJNativeTools(definitions: [SBJAIToolDefinition], relay: SBJNativeToolRelay) throws -> [any Tool] {
    return try definitions.map { definition -> any Tool in
        guard let tool = SBJPathTool(rawValue: definition.name), definition == tool.definition else {
            throw SBJAIError.unsupportedModelInput
        }
        switch tool {
        case .resolve: return SBJNativePathResolveTool(relay: relay)
        case .describe: return SBJNativePathDescribeTool(relay: relay)
        case .read: return SBJNativePathReadTool(relay: relay)
        case .write: return SBJNativePathWriteTool(relay: relay)
        case .remove: return SBJNativePathRemoveTool(relay: relay)
        case .insert: return SBJNativePathInsertTool(relay: relay)
        case .move: return SBJNativePathMoveTool(relay: relay)
        case .transform: return SBJNativePathTransformTool(relay: relay)
        case .ownership: return SBJNativePathOwnershipTool(relay: relay)
        }
    }
}
#endif
