import Foundation
import CoreFoundation
import SBJStructure

/// Small model-facing vocabulary. Its discriminators and literal scalar syntax
/// are protocol data, never interpreted as natural-language intent.
enum SBJStructuralTool: String, CaseIterable, Sendable {
    case discover, resolve, read, calculate, mutate, command

    /// Revision of the active model-facing tool contract, including native adapters.
    /// Increment when tool schemas, argument semantics or evidence contracts change.
    static let revision = 1

    var capability: SBJAIInstructions.Capabilities {
        switch self {
        case .discover: .staticDiscovery
        case .resolve: .runtimeSelection
        case .read: .runtimeReads
        case .calculate: .calculations
        case .mutate: .mutations
        case .command: .commands
        }
    }

    var explanation: String {
        switch self {
        case .discover: "Discover static declarations. Choose roots, inspect, children, descendants or match. Inspect retrieves all static facets. Match takes explicit partial primary-name or canonical-key components, not a sentence."
        case .resolve: "Resolve explicitly selected current instances. A missing member selector requests available member identities. Use history=true to page previously communicated, revision-bound reference addresses. No state changes."
        case .read: "Read current selected values, description, count, presence, children or selected properties. Prefer leaf reads and children for member enumeration. No state changes."
        case .command: "Request an authorized external command on one exact receiver. Supply the declared signature and arguments. A proposal or dispatch is not an acknowledgment; never retry an uncertain outcome."
        case .mutate: "Propose one atomic document transaction using previously resolved reference IDs and typed operands. Never approve through this tool."
        case .calculate: "Invoke an authorized calculation on one explicitly selected receiver. Copy the exact method signature from discovery, and supply every argument. No state changes."
        }
    }

    var definition: SBJAIToolDefinition {
        // JSON Schema is the external provider wire contract, not evidence encoding.
        let integer = ["type": "integer"]
        let text = ["type": "string"]
        func array(_ item: [String: Any]) -> [String: Any] { ["type": "array", "items": item] }
        func choice(_ values: [String]) -> [String: Any] { ["type": "string", "enum": values] }
        func object(_ fields: [String: Any], required: [String]) -> [String: Any] {
            ["type": "object", "properties": fields, "required": required, "additionalProperties": false]
        }
        let scalar = object(["kind": choice(SBJWireScalar.Kind.allCases.map(\.rawValue)), "value": text], required: ["kind", "value"])
        let member = object(["stepIndex": integer, "kind": choice(SBJWireMember.Kind.allCases.map(\.rawValue)), "text": text, "ordinal": integer, "key": scalar, "fieldID": integer], required: ["stepIndex", "kind"])
        var fields: [String: Any] = ["offset": integer, "limit": integer]
        var required: [String] = []
        if self == .mutate {
            fields = ["operations": array(object(["referenceID": text, "operation": text, "operands": array(scalar), "index": integer, "memberIdentity": text, "sourceName": text, "parameterTypes": array(text), "parameterLabels": array(text), "returnType": text], required: ["referenceID", "operation", "operands"]))]
            required = ["operations"]
        } else if self == .discover {
            fields["action"] = choice(SBJWireDiscovery.Action.allCases.map(\.rawValue))
            fields["declarationID"] = integer
            fields["components"] = array(text)
            fields["facets"] = array(choice(["structure", "nomenclature", "constraints", "operations", "relationships"]))
            required = ["action"]
        } else {
            fields["declarationID"] = integer
            fields["members"] = array(member)
            fields["referenceIDs"] = array(text)
            if self == .resolve { fields["history"] = ["type": "boolean"] }
            if self == .read {
                fields["projection"] = choice(SBJWireRead.Projection.allCases.map(\.rawValue))
                fields["propertyIDs"] = array(integer)
                required = ["projection"]
            } else if self == .calculate || self == .command {
                fields.removeValue(forKey: "offset"); fields.removeValue(forKey: "limit")
                fields["sourceName"] = text
                fields["parameterTypes"] = array(text)
                fields["parameterLabels"] = array(text)
                fields["returnType"] = text
                fields["arguments"] = array(scalar)
                required = ["sourceName", "parameterTypes", "parameterLabels", "returnType", "arguments"]
            }
        }
        let schema = object(fields, required: required)
        // All values are statically constructed JSON primitives.
        let data = (try? JSONSerialization.data(withJSONObject: schema, options: [.sortedKeys])) ?? Data()
        return .init(name: rawValue, description: explanation, schema: data)
    }
}

struct SBJWireScalar: Codable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case null, bool, signed, unsigned, number, decimal, text, date, url, data, array, object, dictionary, enumeration
    }
    let kind: Kind
    let value: String

    func decodeValue(index: Int) throws -> SBJSchemaValue {
        var remaining = 512
        return try decodeValue(index: index, depth: 0, remaining: &remaining)
    }

    private struct Field: Decodable {
        let name: String
        let value: SBJWireScalar
    }
    private struct Entry: Decodable {
        let key: SBJWireScalar
        let value: SBJWireScalar
    }
    private struct Enumeration: Decodable {
        let caseName: String
        let payload: [Field]
    }

    private func decodeValue(index: Int, depth: Int, remaining: inout Int) throws -> SBJSchemaValue {
        guard depth <= 12, remaining > 0, value.utf8.count <= 16_384 else { throw SBJSchemaFailure.resourceLimit }
        remaining -= 1
        func fields(_ items: [Field]) throws -> [String: SBJSchemaValue] {
            var result: [String: SBJSchemaValue] = [:]
            for item in items {
                guard !item.name.isEmpty, result[item.name] == nil else { throw SBJSchemaFailure.invalidSelection("Duplicate or empty operand field") }
                result[item.name] = try item.value.decodeValue(index: index, depth: depth + 1, remaining: &remaining)
            }
            return result
        }
        let decoder = JSONDecoder()
        let bytes = Data(value.utf8)
        func invalid() -> SBJSchemaFailure { .invalidArgument(index: index, expectedType: kind.rawValue, diagnostic: "Invalid literal for the declared scalar kind.") }
        switch kind {
        case .array:
            let items = try decoder.decode([SBJWireScalar].self, from: bytes)
            return .array(try items.map { try $0.decodeValue(index: index, depth: depth + 1, remaining: &remaining) })
        case .object:
            return .object(try fields(decoder.decode([Field].self, from: bytes)))
        case .dictionary:
            let items = try decoder.decode([Entry].self, from: bytes)
            return .dictionary(try items.map { item in
                let key = try item.key.decodeValue(index: index, depth: depth + 1, remaining: &remaining)
                let value = try item.value.decodeValue(index: index, depth: depth + 1, remaining: &remaining)
                return .init(key: key, value: value)
            })
        case .enumeration:
            let item = try decoder.decode(Enumeration.self, from: bytes)
            guard !item.caseName.isEmpty else { throw invalid() }
            return .enumeration(caseName: item.caseName, payload: try fields(item.payload))
        case .null:
            guard value.isEmpty else { throw invalid() }; return .null
        case .bool:
            if value == "true" { return .bool(true) }; if value == "false" { return .bool(false) }; throw invalid()
        case .signed:
            guard let v = Int64(value) else { throw invalid() }; return .signed(v)
        case .unsigned:
            guard let v = UInt64(value) else { throw invalid() }; return .unsigned(v)
        case .number:
            guard let v = Double(value), v.isFinite else { throw invalid() }; return .number(v)
        case .decimal:
            // Decimal(string:) can accept a numeric prefix; require full syntax first.
            guard value.range(of: #"^[+-]?(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$"#, options: .regularExpression) != nil,
                  let v = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")), !v.isNaN else { throw invalid() }
            return .decimal(v)
        case .text: return .text(value)
        case .date:
            guard let v = Double(value), v.isFinite else { throw invalid() }; return .date(Date(timeIntervalSince1970: v))
        case .url:
            guard let v = URL(string: value), v.scheme != nil else { throw invalid() }; return .url(v)
        case .data:
            guard let v = Data(base64Encoded: value) else { throw invalid() }; return .data(v)
        }
    }
}

struct SBJWireMember: Codable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable { case identity, title, ordinal, dictionaryKey, fieldEquals, fieldContains, all }
    let stepIndex: Int
    let kind: Kind
    let text: String?
    let ordinal: Int?
    let key: SBJWireScalar?
    let fieldID: Int?
}

struct SBJWireDiscovery: Codable, Sendable {
    enum Action: String, Codable, CaseIterable, Sendable { case roots, inspect, children, descendants, match }
    let action: Action
    let declarationID: Int?
    let components: [String]?
    let facets: [String]?
    let offset: Int?
    let limit: Int?
}

struct SBJWireSelection: Codable, Sendable {
    let history: Bool?
    let declarationID: Int?
    let members: [SBJWireMember]?
    let referenceIDs: [String]?
    let offset: Int?
    let limit: Int?
}

struct SBJWireRead: Codable, Sendable {
    enum Projection: String, Codable, CaseIterable, Sendable { case value, description, count, presence, children, properties }
    let declarationID: Int?
    let members: [SBJWireMember]?
    let referenceIDs: [String]?
    let projection: Projection
    let propertyIDs: [Int]?
    let offset: Int?
    let limit: Int?
}

struct SBJWireMutation: Codable, Sendable {
    struct Operation: Codable, Sendable {
        let referenceID: String
        let operation: String
        let operands: [SBJWireScalar]
        let index: Int?
        let memberIdentity: String?
        let sourceName: String?
        let parameterTypes: [String]?
        let parameterLabels: [String]?
        let returnType: String?
    }
    let operations: [Operation]
}

struct SBJWireCalculation: Codable, Sendable {
    let declarationID: Int?
    let members: [SBJWireMember]?
    let referenceIDs: [String]?
    let sourceName: String
    let parameterTypes: [String]
    /// Empty string denotes an unlabeled parameter; otherwise exact declared label.
    let parameterLabels: [String]
    let returnType: String
    let arguments: [SBJWireScalar]
}

/// The calculation's receiver must be resolved and validated before the
/// canonical method invocation can be constructed. No automatic selection.
enum SBJToolIntent: Sendable {
    case request(SBJSchemaRequest)
    case calculation(selection: SBJStructuralSelection, method: SBJMethodIdentifier, arguments: [SBJSchemaValue])
}

struct SBJStructuralToolDecoder {
    let source: SBJSchemaActor
    let references: [String: SBJResolvedReference]
    let communicatedIDs: Set<Int>

    func decode(tool: SBJStructuralTool, arguments: Data) throws -> SBJToolIntent {
        guard arguments.count <= 16_384 else { throw SBJSchemaFailure.resourceLimit }
        let decoder = JSONDecoder()
        do {
            let json = try JSONSerialization.jsonObject(with: arguments)
            let schema = try JSONSerialization.jsonObject(with: tool.definition.schema)
            try validateShape(json, schema: schema, depth: 0)
            switch tool {
            case .discover:
                let a = try decoder.decode(SBJWireDiscovery.self, from: arguments)
                let page = try pagination(a.offset, a.limit)
                guard (a.action != .roots && a.action != .match) || a.declarationID == nil,
                      a.action == .match || (a.components ?? []).isEmpty,
                      a.action == .inspect || (a.facets ?? []).isEmpty else {
                    throw SBJSchemaFailure.invalidSelection("Arguments do not apply to the chosen discovery action.")
                }
                switch a.action {
                case .roots: return .request(.discovery(.roots(page)))
                case .inspect:
                    let facets = try Set((a.facets ?? ["structure", "nomenclature", "constraints", "operations", "relationships"]).map { value -> SBJDeclarationFacet in
                        switch value { case "structure": .structure; case "nomenclature": .nomenclature; case "constraints": .constraints; case "operations": .operations; case "relationships": .relationships; default: throw SBJSchemaFailure.invalidSelection("Unknown inspection facet.") }
                    })
                    return .request(.discovery(.inspect(.init(address: try address(a.declarationID), facets: facets))))
                case .children: return .request(.discovery(.children(try address(a.declarationID), page: page)))
                case .descendants: return .request(.discovery(.descendants(try address(a.declarationID), page: page)))
                case .match: return .request(.discovery(.match(.init(components: a.components ?? []), page: page)))
                }
            case .resolve:
                let a = try decoder.decode(SBJWireSelection.self, from: arguments)
                let page = try pagination(a.offset, a.limit)
                if a.history == true {
                    guard a.declarationID == nil, a.members == nil, a.referenceIDs == nil else {
                        throw SBJSchemaFailure.invalidSelection("History cannot be combined with a target selector.")
                    }
                    return .request(.selection(.history(references.values.sorted { $0.referenceID < $1.referenceID }, page: page)))
                }
                return .request(.selection(.resolve(try selection(a.declarationID, a.members, a.referenceIDs), page: page)))
            case .read:
                let a = try decoder.decode(SBJWireRead.self, from: arguments)
                let target = try selection(a.declarationID, a.members, a.referenceIDs)
                let projection: SBJReadProjection
                guard a.projection == .properties || (a.propertyIDs ?? []).isEmpty else { throw SBJSchemaFailure.invalidSelection("propertyIDs requires the properties projection.") }
                switch a.projection {
                case .value: projection = .value
                case .description: projection = .description
                case .count: projection = .count
                case .presence: projection = .presence
                case .children: projection = .children
                case .properties:
                    guard let ids = a.propertyIDs, !ids.isEmpty else { throw SBJSchemaFailure.invalidSelection("Supply explicit property declaration IDs.") }
                    let bases = try paths(target)
                    guard let base = bases.first, bases.allSatisfy({ $0 == base }) else { throw SBJSchemaFailure.invalidSelection("Property projection requires selections of one declaration.") }
                    projection = .properties(try ids.map { id in
                        let path = try declarationPath(id)
                        guard path.starts(with: base), path.count > base.count else { throw SBJSchemaFailure.invalidSelection("Property ID is not a descendant of the selection.") }
                        return Array(path.dropFirst(base.count))
                    })
                }
                return .request(.read(.init(selection: target, projection: projection, page: try pagination(a.offset, a.limit))))
            case .mutate:
                let a = try decoder.decode(SBJWireMutation.self, from: arguments)
                guard !a.operations.isEmpty else { throw SBJSchemaFailure.invalidSelection("Empty transaction") }
                let operations = try a.operations.map { item -> SBJExecutionRequest in
                    guard let reference = references[item.referenceID] else { throw SBJSchemaFailure.invalidSelection("Unknown reference ID") }
                    let target = reference.address
                    let values = try item.operands.enumerated().map { try $0.element.decodeValue(index: $0.offset) }
                    func require(_ count: Int) throws {
                        guard values.count == count else { throw SBJSchemaFailure.invalidSelection("Incorrect operand count") }
                    }
                    func scalar() throws -> SBJSchemaValue { try require(1); return values[0] }
                    func text(_ i: Int) throws -> String {
                        guard case .text(let value) = values[i] else { throw SBJSchemaFailure.invalidSelection("Expected text") }; return value
                    }
                    func index() throws -> Int { guard let index = item.index, index >= 0 else { throw SBJSchemaFailure.invalidSelection("Expected index") }; return index }
                    func member() throws -> SBJMemberSelector { guard let identity = item.memberIdentity else { throw SBJSchemaFailure.invalidSelection("Expected member identity") }; return .identity(identity) }
                    let indexOperations = ["insert", "move"]
                    let memberOperations = ["remove", "replace", "move", "duplicate", "replaceMember", "removeMember"]
                    guard indexOperations.contains(item.operation) == (item.index != nil), memberOperations.contains(item.operation) == (item.memberIdentity != nil) else { throw SBJSchemaFailure.invalidSelection("Unexpected or missing selector") }
                    if item.operation != "method" {
                        guard item.sourceName == nil, item.parameterTypes == nil, item.parameterLabels == nil, item.returnType == nil else { throw SBJSchemaFailure.invalidSelection("Unexpected method signature") }
                    }
                    switch item.operation {
                    case "assign": return .value(target, .assign(try scalar()))
                    case "toggle": try require(0); return .value(target, .toggle)
                    case "increase": return .value(target, .increase(try scalar()))
                    case "decrease": return .value(target, .decrease(try scalar()))
                    case "multiply": return .value(target, .multiply(try scalar()))
                    case "divide": return .value(target, .divide(try scalar()))
                    case "advanceDate": try require(1); guard let seconds = values[0].swiftOperand(as: Double.self) as? Double else { throw SBJSchemaFailure.unsupportedOperation }; return .value(target, .advanceDate(seconds))
                    case "appendText": try require(1); return .value(target, .appendText(try text(0)))
                    case "prependText": try require(1); return .value(target, .prependText(try text(0)))
                    case "removeText": try require(1); return .value(target, .removeText(try text(0)))
                    case "replaceText": try require(2); return .value(target, .replaceText(try text(0), with: try text(1)))
                    case "append": return .collection(target, .append(.value(try scalar())))
                    case "appendDefault": try require(0); return .collection(target, .append(.declaredDefault))
                    case "insert": return .collection(target, .insert(.value(try scalar()), at: try index()))
                    case "remove": try require(0); return .collection(target, .remove(try member()))
                    case "replace": return .collection(target, .replace(try member(), with: try scalar()))
                    case "move": try require(0); return .collection(target, .move(try member(), to: try index()))
                    case "duplicate": try require(0); return .collection(target, .duplicate(try member()))
                    case "clear": try require(0); return .collection(target, .clear)
                    case "putKey": try require(2); return .collection(target, .putKey(values[0], value: values[1]))
                    case "insertKey": try require(2); return .collection(target, .insertKey(values[0], value: values[1]))
                    case "replaceKey": try require(2); return .collection(target, .replaceKey(values[0], value: values[1]))
                    case "removeKey": return .collection(target, .removeKey(try scalar()))
                    case "insertMember": return .collection(target, .insertMember(.value(try scalar())))
                    case "replaceMember": return .collection(target, .replaceMember(try member(), with: try scalar()))
                    case "removeMember": try require(0); return .collection(target, .removeMember(try member()))
                    case "setOptional": return .collection(target, .setOptional(.value(try scalar())))
                    case "initializeOptional": try require(0); return .collection(target, .setOptional(.declaredDefault))
                    case "clearOptional": try require(0); return .collection(target, .clearOptional)
                    case "method":
                        guard let name = item.sourceName, let labels = item.parameterLabels, let types = item.parameterTypes, let result = item.returnType, labels.count == types.count else { throw SBJSchemaFailure.invalidSelection("Incomplete method signature") }
                        let method = SBJMethodIdentifier(sourceName: name, parameters: zip(labels, types).map { .init(label: $0.0.isEmpty ? nil : $0.0, typeName: $0.1) }, returnTypeName: result)
                        return .method(.init(receiver: target, method: method, arguments: values, intent: .propose))
                    default: throw SBJSchemaFailure.unsupportedOperation
                    }
                }
                return .request(.execute(.transaction(operations)))
            case .calculate, .command:
                let a = try decoder.decode(SBJWireCalculation.self, from: arguments)
                guard a.parameterLabels.count == a.parameterTypes.count else { throw SBJSchemaFailure.invalidSelection("Parameter label/type counts differ.") }
                let method = SBJMethodIdentifier(sourceName: a.sourceName, parameters: zip(a.parameterLabels, a.parameterTypes).map { .init(label: $0.0.isEmpty ? nil : $0.0, typeName: $0.1) }, returnTypeName: a.returnType)
                let args = try a.arguments.enumerated().map { try $0.element.decodeValue(index: $0.offset) }
                return .calculation(selection: try selection(a.declarationID, a.members, a.referenceIDs), method: method, arguments: args)
            }
        } catch let failure as SBJSchemaFailure { throw failure }
        catch { throw SBJSchemaFailure.invalidSelection("Invalid tool arguments: \(String(describing: error))") }
    }

    /// Validate only the simple closed JSON schema vocabulary we generate.
    /// JSONDecoder alone would silently ignore unknown operation fields.
    private func validateShape(_ value: Any, schema raw: Any, depth: Int) throws {
        guard depth <= 12, let schema = raw as? [String: Any], let type = schema["type"] as? String else {
            throw SBJSchemaFailure.invalidSelection("Invalid or overly nested tool argument.")
        }
        func invalid() -> SBJSchemaFailure { .invalidSelection("Tool arguments do not match the registered schema.") }
        switch type {
        case "object":
            guard let object = value as? [String: Any], let fields = schema["properties"] as? [String: Any],
                  let required = schema["required"] as? [String], required.allSatisfy({ object[$0] != nil }),
                  object.keys.allSatisfy({ fields[$0] != nil }) else { throw invalid() }
            for (key, item) in object { try validateShape(item, schema: fields[key]!, depth: depth + 1) }
        case "array":
            guard let items = value as? [Any], items.count <= 64, let itemSchema = schema["items"] else { throw invalid() }
            for item in items { try validateShape(item, schema: itemSchema, depth: depth + 1) }
        case "string":
            guard let string = value as? String else { throw invalid() }
            if let allowed = schema["enum"] as? [String], !allowed.contains(string) { throw invalid() }
        case "boolean":
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { throw invalid() }
        case "integer":
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue.isFinite, number.doubleValue.rounded(.towardZero) == number.doubleValue else { throw invalid() }
        default: throw invalid()
        }
    }

    private func address(_ id: Int?) throws -> SBJDeclarationAddress {
        guard let id, id >= 0 else { throw SBJSchemaFailure.invalidSelection("Supply a nonnegative declaration ID from discovery.") }
        let result = SBJDeclarationAddress.identifier(.init(namespace: source.namespace, ordinal: id))
        guard communicatedIDs.contains(id) else { throw SBJSchemaFailure.invalidSelection("Declaration ID was not communicated; discover the target first.") }
        guard source.declarationPath(for: result) != nil else { throw SBJSchemaFailure.unknownDeclaration(result) }
        return result
    }
    private func declarationPath(_ id: Int) throws -> SBJDeclarationPath {
        let a = try address(id)
        guard let path = source.declarationPath(for: a) else { throw SBJSchemaFailure.unknownDeclaration(a) }
        return path
    }
    private func pagination(_ offset: Int?, _ limit: Int?) throws -> SBJSchemaPageRequest {
        let page = SBJSchemaPageRequest(offset: offset ?? 0, limit: limit ?? 8)
        guard page.offset >= 0, (1...32).contains(page.limit) else { throw SBJSchemaFailure.invalidPagination(page) }
        return page
    }
    private func paths(_ target: SBJStructuralSelection) throws -> [SBJDeclarationPath] {
        switch target {
        case .declaration(let a, _):
            guard let path = source.declarationPath(for: a) else { throw SBJSchemaFailure.unknownDeclaration(a) }; return [path]
        case .instances(let addresses): return addresses.map(\.declaration)
        case .references(let refs): return refs.map(\.address.declaration)
        }
    }
    private func selection(_ id: Int?, _ members: [SBJWireMember]?, _ ids: [String]?) throws -> SBJStructuralSelection {
        if let ids, !ids.isEmpty {
            guard id == nil, (members ?? []).isEmpty, ids.count <= 32, Set(ids).count == ids.count else { throw SBJSchemaFailure.invalidSelection("Use either distinct reference IDs or a declaration and its member selectors.") }
            return .references(try ids.map { id in
                guard let r = references[id] else { throw SBJSchemaFailure.invalidSelection("Unknown reference ID; resolve the current target first.") }; return r
            })
        }
        let a = try address(id)
        guard let path = source.declarationPath(for: a) else { throw SBJSchemaFailure.unknownDeclaration(a) }
        let selectors = try (members ?? []).map { member -> SBJMemberSelection in
            guard path.indices.contains(member.stepIndex), path[member.stepIndex] == .member else { throw SBJSchemaFailure.invalidSelection("Selector stepIndex must identify a canonical member step.") }
            func literal() throws -> String { guard let text = member.text else { throw SBJSchemaFailure.invalidSelection("Missing literal selector text.") }; return text }
            func key() throws -> SBJSchemaValue { guard let value = member.key else { throw SBJSchemaFailure.invalidSelection("Missing typed selector value.") }; return try value.decodeValue(index: member.stepIndex) }
            func relativeField() throws -> SBJDeclarationPath {
                guard let fieldID = member.fieldID else { throw SBJSchemaFailure.invalidSelection("Missing field declaration ID.") }
                let field = try declarationPath(fieldID)
                let prefix = Array(path.prefix(member.stepIndex + 1))
                guard field.starts(with: prefix), field.count > prefix.count else { throw SBJSchemaFailure.invalidSelection("Field is not relative to the selected member.") }
                // Dictionary member values have a virtual member step followed by dictionaryValue.
                let suffix = Array(field.dropFirst(prefix.count))
                if suffix.first == .dictionaryValue { return Array(suffix.dropFirst()) }
                return suffix
            }
            let permitsText = [.identity, .title, .fieldContains].contains(member.kind)
            let permitsOrdinal = member.kind == .ordinal
            let permitsKey = member.kind == .dictionaryKey || member.kind == .fieldEquals
            let permitsField = member.kind == .fieldEquals || member.kind == .fieldContains
            guard permitsText || member.text == nil, permitsOrdinal || member.ordinal == nil,
                  permitsKey || member.key == nil, permitsField || member.fieldID == nil else {
                throw SBJSchemaFailure.invalidSelection("Selector contains fields incompatible with its kind.")
            }
            let selector: SBJMemberSelector
            switch member.kind {
            case .identity: selector = .identity(try literal())
            case .title: selector = .title(try literal())
            case .ordinal:
                guard let ordinal = member.ordinal, ordinal >= 0 else { throw SBJSchemaFailure.invalidSelection("Supply a zero-based ordinal.") }; selector = .ordinal(ordinal)
            case .dictionaryKey: selector = .dictionaryKey(try key())
            case .fieldEquals: selector = .fieldEquals(try relativeField(), try key())
            case .fieldContains: selector = .fieldContains(try relativeField(), literal: try literal())
            case .all: selector = .all
            }
            return .init(stepIndex: member.stepIndex, selector: selector)
        }
        guard Set(selectors.map(\.stepIndex)).count == selectors.count else { throw SBJSchemaFailure.invalidSelection("Each member step may be selected only once.") }
        return .declaration(a, members: selectors)
    }
}
