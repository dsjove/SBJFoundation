#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

/// A session-specific union of disjoint decisions. The generated object contains
/// exactly one named field, not a free-form JSON argument string.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeGuidedDecision {
    let schema: GenerationSchema
    private let tools: Set<String>

    init(definitions: [SBJAIToolDefinition]) throws {
        tools = Set(definitions.map(\.name))
        guard tools.count == definitions.count else { throw SBJAIError.unsupportedModelInput }
        var choices = [Self.choice(name: "response", description: "Answer the User with sufficient information, or ask about unclear User intent or a required decision; not missing structural knowledge", type: String.self)]
        for definition in definitions {
            guard let tool = SBJStructuralTool(rawValue: definition.name), definition == tool.definition else {
                throw SBJAIError.unsupportedModelInput
            }
            switch tool {
            case .discover: choices.append(Self.choice(name: definition.name, description: "Ask the Information Source for missing structural knowledge. Start with roots when the target declaration is unknown; inspect, navigate or match explicit primary names or canonical keys as needed.", type: SBJNativeDiscoverTool.Arguments.self))
            case .resolve: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativeResolveTool.Arguments.self))
            case .read: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativeReadTool.Arguments.self))
            case .calculate: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativeCalculateTool.Arguments.self))
            case .mutate: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativeMutationTool.Arguments.self))
            case .command: choices.append(Self.choice(name: definition.name, description: definition.description, type: SBJNativeCommandTool.Arguments.self))
            }
        }
        schema = try GenerationSchema(root: .init(name: "GuidedDecision", description: "Choose one Information Source operation when evidence is missing, otherwise one User response", anyOf: choices), dependencies: [])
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
        guard tools.contains(name), let tool = SBJStructuralTool(rawValue: name) else { throw SBJAIError.unexpectedModelOutput }
        let arguments: Data
        switch tool {
        case .discover: arguments = try encode(content.value(SBJNativeDiscoverTool.Arguments.self, forProperty: name))
        case .resolve: arguments = try encode(content.value(SBJNativeResolveTool.Arguments.self, forProperty: name))
        case .read: arguments = try encode(content.value(SBJNativeReadTool.Arguments.self, forProperty: name))
        case .calculate: arguments = try encode(content.value(SBJNativeCalculateTool.Arguments.self, forProperty: name))
        case .mutate: arguments = try encode(content.value(SBJNativeMutationTool.Arguments.self, forProperty: name))
        case .command: arguments = try encode(content.value(SBJNativeCommandTool.Arguments.self, forProperty: name))
        }
        return .toolCalls([.init(id: UUID().uuidString, name: name, arguments: arguments)], accompanyingText: nil)
    }

    private func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}
#endif
