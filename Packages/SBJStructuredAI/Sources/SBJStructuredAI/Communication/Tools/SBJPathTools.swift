import Foundation
import SBJStructuredSemantics

extension SBJAIConfiguration {
    // Existing custom providers can migrate explicitly. Native providers never
    // fall back to declaration IDs or the registration-only prototype.
    var effectivePathTooling: SBJAIToolingStrategy? {
        if let toolingStrategy { return toolingStrategy }
        if case .provider = model { return nil }
        return .specialized
    }
}

enum SBJPathTool: String, CaseIterable, Sendable {
    static let revision = 7
    case resolve, describe, read, write, remove, insert, move, transform, ownership

    var capability: SBJAIInstructions.Capabilities {
        switch self {
        case .resolve, .describe: .staticDiscovery
        case .read: .runtimeReads
        default: .mutations
        }
    }
    static func available(strategy: SBJAIToolingStrategy, capabilities: SBJAIInstructions.Capabilities) -> [Self] {
        let common: [Self] = [.resolve, .describe, .read]
        let changes: [Self]
        switch strategy {
        case .specialized: changes = [.write, .remove, .insert, .move]
        case .consolidated: changes = [.transform]
        case .hybrid: changes = [.write, .ownership]
        }
        return (common + changes).filter { capabilities.contains($0.capability) }
    }
    var explanation: String {
        switch self {
        case .resolve: "Find declared or current targets by approximate primary names or canonical keys."
        case .describe: "Discover declared meaning, nomenclature and child relationships at an exact path; not values."
        case .read: "Obtain current application information at an exact path."
        case .write: "Assign a typed value at an exact path."
        case .remove: "Clear an optional or collection, or remove one selected collection member."
        case .insert: "Insert a value or declared default into a collection."
        case .move: "Reorder a member within its collection."
        case .transform: "Apply one atomic sequence of write, remove, insert or move operations."
        case .ownership: "Apply one atomic sequence of remove, insert or move operations."
        }
    }
    var definition: SBJAIToolDefinition {
        let string = ["type": "string"]
        let integer = ["type": "integer"]
        func object(_ fields: [String: Any], _ required: [String]) -> [String: Any] {
            ["type": "object", "properties": fields, "required": required, "additionalProperties": false]
        }
        func array(_ item: [String: Any]) -> [String: Any] { ["type": "array", "items": item] }
        func choice(_ values: [String]) -> [String: Any] { ["type": "string", "enum": values] }
        let component = object(["key": string, "ordinal": integer], [])
        let path = array(component)
        let value = object(["kind": choice(SBJWireScalar.Kind.allCases.map(\.rawValue)), "value": string], ["kind", "value"])
        let destination = object(["kind": choice(["ordinal", "first", "last", "up", "down"]), "ordinal": integer], ["kind"])
        let insertion = object(["kind": choice(["ordinal", "first", "last"]), "ordinal": integer], ["kind"])
        let operation = object(["operation": choice(self == .ownership ? ["remove", "insert", "move"] : ["write", "remove", "insert", "move"]), "path": path, "value": value, "member": component, "destination": destination], ["operation", "path"])
        let schema: [String: Any]
        switch self {
        case .resolve: schema = object(["keys": array(string)], ["keys"])
        case .describe, .read: schema = object(["path": path], ["path"])
        case .remove: schema = object(["path": path, "member": component], ["path"])
        case .write: schema = object(["path": path, "value": value], ["path", "value"])
        case .insert: schema = object(["path": path, "destination": insertion, "value": value], ["path", "destination"])
        case .move: schema = object(["path": path, "member": component, "destination": destination], ["path", "member", "destination"])
        case .transform, .ownership: schema = object(["operations": array(operation)], ["operations"])
        }
        return .init(name: rawValue, description: explanation, schema: (try? JSONSerialization.data(withJSONObject: schema, options: [.sortedKeys])) ?? Data())
    }

    func request(arguments: Data) throws -> SBJPathRequest {
        guard arguments.count <= 16_384 else { throw SBJSchemaFailure.resourceLimit }
        try SBJToolArgumentShape.validate(JSONSerialization.jsonObject(with: arguments),
            schema: JSONSerialization.jsonObject(with: definition.schema), depth: 0)
        let decoder = JSONDecoder()
        if self == .resolve {
            return .resolve(keys: try decoder.decode(Keys.self, from: arguments).keys)
        }
        if self == .transform || self == .ownership {
            let batch = try decoder.decode(Batch.self, from: arguments).operations
            guard !batch.isEmpty, batch.count <= 64 else { throw SBJAIError.unsupportedModelInput }
            return .transform(try batch.map { operation in
                guard let name = operation.operation, let tool = Self(rawValue: name), [.write, .remove, .insert, .move].contains(tool), self != .ownership || tool != .write else { throw SBJAIError.unsupportedModelInput }
                return try operation.transformation(tool: tool)
            })
        }
        let operation = try decoder.decode(Operation.self, from: arguments)
        guard operation.operation == nil else { throw SBJAIError.unsupportedModelInput }
        switch self {
        case .describe, .read:
            guard operation.member == nil, operation.destination == nil, operation.value == nil else { throw SBJAIError.unsupportedModelInput }
            let path = try operation.resolvedPath()
            return self == .describe ? .describe(path: path) : .read(path: path)
        default: return .transform([try operation.transformation(tool: self)])
        }
    }
    private struct Keys: Decodable { let keys: [String] }
    private struct Batch: Decodable { let operations: [Operation] }
    private struct Component: Decodable {
        let key: String?
        let ordinal: Int?
        func member() throws -> SBJSemanticMemberReference {
            if let key, ordinal == nil { return .key(key) }
            if let ordinal, key == nil, ordinal > 0 { return .ordinal(ordinal) }
            throw SBJAIError.unsupportedModelInput
        }
    }
    private struct Destination: Decodable {
        let kind: String
        let ordinal: Int?
        func move() throws -> SBJSemanticMoveDestination {
            if kind == "ordinal", let ordinal, ordinal > 0 { return .ordinal(ordinal) }
            guard ordinal == nil else { throw SBJAIError.unsupportedModelInput }
            switch kind {
            case "first": return .first
            case "last": return .last
            case "up": return .up
            case "down": return .down
            default: throw SBJAIError.unsupportedModelInput
            }
        }
        func insert() throws -> SBJSemanticInsertDestination {
            switch try move() {
            case .ordinal(let n): return .ordinal(n)
            case .first: return .first
            case .last: return .last
            default: throw SBJAIError.unsupportedModelInput
            }
        }
    }
    private struct Operation: Decodable {
        let operation: String?
        let path: [Component]
        let value: SBJWireScalar?
        let member: Component?
        let destination: Destination?
        func resolvedPath() throws -> SBJResolvedKeyPath {
            try .init(components: path.map { component in
                switch try component.member() {
                case .key(let key): return .key(key)
                case .ordinal(let n): return .ordinal(n)
                }
            })
        }
        func transformation(tool: SBJPathTool) throws -> SBJSemanticTransformation {
            let path = try resolvedPath()
            switch tool {
            case .write:
                guard let value, member == nil, destination == nil else { break }
                return .write(path: path, value: try value.decodeValue(index: 0))
            case .remove:
                guard value == nil, destination == nil else { break }
                if let member { return .removeMember(collection: path, member: try member.member()) }
                return .remove(path: path)
            case .insert:
                guard let destination, member == nil else { break }
                return .insert(collection: path, destination: try destination.insert(), value: try value?.decodeValue(index: 0))
            case .move:
                guard let member, let destination, value == nil else { break }
                return .move(collection: path, member: try member.member(), destination: try destination.move())
            default: break
            }
            throw SBJAIError.unsupportedModelInput
        }
    }
}
