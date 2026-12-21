#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

/// A session-specific union of disjoint decisions. The generated object contains
/// exactly one named field, not a free-form JSON argument string.
/// Native constrained generation helps enforce output shape, not tool choice
/// or intent. This is a framework-managed alternative to Apple Tool calling;
/// both strategies require live evaluation of meaningful tool trajectories.
/// https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeGuidedDecision {
    let schema: GenerationSchema
    private let tools: Set<String>

    init(definitions: [SBJAIToolDefinition]) throws {
        tools = Set(definitions.map(\.name))
        guard tools.count == definitions.count else { throw SBJAIError.unsupportedModelInput }
        var choices = [Self.choice(name: "response", description: "Reply directly to the User or ask a focused clarifying question.", type: String.self)]
        for definition in definitions {
            guard let tool = SBJPathTool(rawValue: definition.name), definition == tool.definition else {
                throw SBJAIError.unsupportedModelInput
            }
            switch tool {
            case .resolve: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathResolveTool.Arguments.self))
            case .describe: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathDescribeTool.Arguments.self))
            case .read: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathReadTool.Arguments.self))
            case .write: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathWriteTool.Arguments.self))
            case .remove: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathRemoveTool.Arguments.self))
            case .insert: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathInsertTool.Arguments.self))
            case .move: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathMoveTool.Arguments.self))
            case .transform: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathTransformTool.Arguments.self))
            case .ownership: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativePathOwnershipTool.Arguments.self))
            }
        }
        schema = try GenerationSchema(root: .init(name: "GuidedDecision", description: "Choose a User response, or one tool required by the User’s request.", anyOf: choices), dependencies: [])
    }

    private static func choice<T: Generable>(name: String, description: String, type: T.Type) -> DynamicGenerationSchema {
        .init(name: "Decision_" + name, description: description, properties: [
            .init(name: name, description: nil, schema: .init(type: type), isOptional: false)
        ])
    }

    /// The actual schema supplied to Foundation Models, not the neutral tool registration.
    var auditDescription: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        if let data = try? encoder.encode(schema) { return String(decoding: data, as: UTF8.self) }
        return schema.debugDescription
    }

    func output(_ content: GeneratedContent) throws -> SBJAIModelOutput {
        guard content.isComplete, let object = try JSONSerialization.jsonObject(with: Data(content.jsonString.utf8)) as? [String: Any],
              object.count == 1, let name = object.keys.first else { throw SBJAIError.unexpectedModelOutput }
        if name == "response" {
            guard let text = object[name] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw SBJAIError.unexpectedModelOutput }
            return .text(text)
        }
        guard tools.contains(name), let tool = SBJPathTool(rawValue: name) else { throw SBJAIError.unexpectedModelOutput }
        let arguments: Data
        switch tool {
            case .resolve: arguments = try encode(content.value(SBJNativePathResolveTool.Arguments.self, forProperty: name))
            case .describe: arguments = try encode(content.value(SBJNativePathDescribeTool.Arguments.self, forProperty: name))
            case .read: arguments = try encode(content.value(SBJNativePathReadTool.Arguments.self, forProperty: name))
            case .write: arguments = try encode(content.value(SBJNativePathWriteTool.Arguments.self, forProperty: name))
            case .remove: arguments = try encode(content.value(SBJNativePathRemoveTool.Arguments.self, forProperty: name))
            case .insert: arguments = try encode(content.value(SBJNativePathInsertTool.Arguments.self, forProperty: name))
            case .move: arguments = try encode(content.value(SBJNativePathMoveTool.Arguments.self, forProperty: name))
            case .transform: arguments = try encode(content.value(SBJNativePathTransformTool.Arguments.self, forProperty: name))
            case .ownership: arguments = try encode(content.value(SBJNativePathOwnershipTool.Arguments.self, forProperty: name))
        }
        return .toolCalls([.init(id: UUID().uuidString, name: name, arguments: arguments)])
    }

    private func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}
#endif
