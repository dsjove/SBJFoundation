import Foundation

/// The shared contract; native adapters retain their own argument generation.
enum SBJAIToolID: String, CaseIterable, Sendable {
    case readValue
    case readKeys
    case readDescription
    case readCollectionState
    case findPaths
    case discoverStructure
    case findMembers
    case mutateValue
    case mutateCollection

    var description: String {
        switch self {
        case .readValue:
            "Read a current value. Status is not a value."
        case .readKeys:
            """
                List collection member keys.
                Copy returned keys unchanged, including literal: keys.
                @n selects a one-based array member.
                where content has:text or where content is:text selects a unique member.
                """
        case .readDescription:
            "Read field metadata; * selects array or dictionary member metadata without a live member."
        case .readCollectionState:
            "Read collection count, member count, or optional state."
        case .findPaths:
            "Find ranked semantic addresses for a field concept. A candidate includes a declaration path and may include a current address. Use the selected address when present; resolve remaining * slots at memberPositions (one-based). Scores are hints, not certainty."
        case .discoverStructure:
            "List immediate declaration paths under a template path (empty for root). Use offset 0 first, then returned nextOffset. No live member selection needed."
        case .findMembers:
            "Find addressable live collection members by semantic name or key. Empty query lists a page. Use offset 0 first, then returned nextOffset; copy returned keys unchanged. Unaddressable counts members lacking unique keys."
        case .mutateValue:
            "Propose a leaf value change."
        case .mutateCollection:
            """
                Count or propose a collection edit.
                Omit value to create a default member.
                """
        }
    }
    var includesSchemaInInstructions: Bool { true }

    var fields: [SBJAIToolField] {
        let path = SBJAIToolField(name: "keyPath", type: .stringArray, required: true, description: SBJAINativeToolGuidance.nativePathGuide)
        switch self {
        case .findPaths:
            return [.init(name: "query", type: .string, required: true, description: SBJAIToolArgumentGuide.semanticQuery)]
        case .discoverStructure:
            return [.init(name: "keyPath", type: .stringArray, required: true, description: SBJAIToolArgumentGuide.branchPath), .init(name: "offset", type: .integer, required: true, description: SBJAIToolArgumentGuide.discoveryOffset)]
        case .findMembers:
            return [path, .init(name: "query", type: .string, required: true, description: SBJAIToolArgumentGuide.memberQuery), .init(name: "offset", type: .integer, required: true, description: SBJAIToolArgumentGuide.discoveryOffset)]
        case .mutateValue:
            return [path, .init(name: "value", type: .string, required: true, description: SBJAIToolArgumentGuide.leafValue)]
        case .mutateCollection:
            return [path,
                    .init(name: "operation", type: .string, required: true, description: SBJAIToolArgumentGuide.operation),
                    .init(name: "member", type: .string, required: false, description: SBJAIToolArgumentGuide.member),
                    .init(name: "position", type: .integer, required: false, description: SBJAIToolArgumentGuide.position),
                    .init(name: "value", type: .string, required: false, description: SBJAIToolArgumentGuide.collectionValue)]
        default: return [path]
        }
    }

    var descriptor: SBJAIToolDescriptor {
        .init(name: rawValue, description: description, includesSchemaInInstructions: includesSchemaInInstructions)
    }
}

struct SBJAIToolField: Sendable {
    enum Kind: String, Sendable { case string, integer, stringArray }
    let name: String
    let type: Kind
    let required: Bool
    let description: String
}

enum SBJAIToolArgumentGuide {
    static let branchPath = "Exact declaration template components, including * for collection layers; empty array for root."
    static let discoveryOffset = "Zero-based page offset; start at 0, then use returned nextOffset."
    static let memberQuery = "Member name or key, or empty to enumerate addressable members."
    static let semanticQuery = "Field concept with relevant parent context, including known member names when relevant."
    static let leafValue = "New value as text; enum case name; measurement amount in its current unit."
    static let operation = "count (optional presence), countMembers (contents), add, insert, remove, replace, move, duplicate, clear, put (dictionary), set/clearOptional (optional wrapper)."
    static let member = "Existing collection member key, @ordinal or content selector; raw new dictionary key for add/put; @1 for existing optional."
    static let position = "One-based insertion or final move position."
    static let collectionValue = "Scalar text. Omit for default initialization; edit fields in later turns."
}

extension SBJAIToolID {
    /// Portable argument schema. Apple still generates its native schema from
    /// @Generable, preserving the exact native representation and field order.
    func jsonArgumentSchema() throws -> Data {
        let properties = Dictionary(uniqueKeysWithValues: fields.map { field -> (String, [String: Any]) in
            var schema: [String: Any] = ["description": field.description]
            switch field.type {
            case .string: schema["type"] = "string"
            case .integer: schema["type"] = "integer"
            case .stringArray:
                schema["type"] = "array"
                schema["items"] = ["type": "string"]
            }
            if !field.required, let type = schema["type"] as? String { schema["type"] = [type, "null"] }
            return (field.name, schema)
        })
        return try JSONSerialization.data(withJSONObject: [
            "type": "object", "title": "Arguments", "additionalProperties": false,
            "properties": properties, "required": fields.filter(\.required).map(\.name)
        ], options: [.sortedKeys])
    }
}
