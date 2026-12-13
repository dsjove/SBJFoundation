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
            "Read a current value at a live address. Status is not a value. Never use a read to request a change."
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
            "Optional AI-service retrieval for a field concept; if unavailable or empty, use discoverStructure. A candidate includes a declaration path and may include a current address. Use the selected address when present; resolve remaining * slots at memberPositions (one-based). Scores are hints, not certainty."
        case .discoverStructure:
            "Inspect a template declaration and page its immediate children, including types, aliases and child counts (empty path for root). Use offset 0 first, then returned nextOffset. No live member selection needed. Use readDescription for complete metadata."
        case .findMembers:
            "Filter addressable live collection members by a literal title or key substring. Empty query lists a page. Use offset 0 first, then returned nextOffset; copy returned keys unchanged. Unaddressable counts members lacking unique keys."
        case .mutateValue:
            "Request a proposed leaf replacement. The actor checks authority and validates actual differences for mandatory human confirmation; the result reports the actual outcome."
        case .mutateCollection:
            """
                Count a collection or request a proposed collection or optional-wrapper edit. Counts do not change content. Edits require human confirmation.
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
    static let memberQuery = "Literal member title/key substring, or empty to enumerate addressable members. Not a natural-language query."
    static let semanticQuery = "Field concept with relevant parent context, including known member names when relevant."
    static let leafValue = "Proposed replacement as text; digits for numbers, enum case name, measurement amount in its current unit. Not an applied value."
    static let operation = """
        Select one supported operation for the collection type:
        count: count or optional presence; countMembers: count contained members. Neither changes content.
        add: append array element, insert set member or add dictionary key; value, plus member for dictionary key.
        insert: insert array element at position; value and position.
        remove: member; replace: member and value; move: member and final position (array); duplicate: member.
        clear: no member, position or value. put: dictionary member (raw key) and value.
        set: initialize optional wrapper with value; clearOptional: no member, position or value.
        Omit unused arguments. Use only operations supported by the target. All changes are proposals for human confirmation.
        """
    static let member = "Existing collection member key, @ordinal or content selector; raw new dictionary key for add/put; @1 for existing optional."
    static let position = "One-based insertion or final move position."
    static let collectionValue = "Proposed scalar text. For creation or replacement, omit only when default initialization is intended and supported. Edit individual fields in later turns. Omit for counts, removal, movement, duplication and clearing."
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
