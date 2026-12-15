#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
final class SBJNativeToolRelay {
    private var active: (id: UUID, handler: SBJAIExecuteTool)?
    func begin(_ handler: @escaping SBJAIExecuteTool) -> UUID {
        let id = UUID()
        active = (id, handler)
        return id
    }
    func end(_ id: UUID) { if active?.id == id { active = nil } }
    func execute(name: String, arguments: Data) async throws -> String {
        try Task.checkCancellation()
        guard let active else { throw SBJAIError.unsupportedModelInput }
        let result = try await active.handler(.init(id: UUID().uuidString, name: name, arguments: arguments))
        try Task.checkCancellation()
        guard self.active?.id == active.id else { throw CancellationError() }
        return result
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
