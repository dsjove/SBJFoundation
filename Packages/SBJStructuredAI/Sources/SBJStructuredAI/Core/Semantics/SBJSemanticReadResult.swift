import Foundation

/// Deterministic query outcomes. The model receives compact text, not a
/// dictionary of transport fields. SBJSemanticValue represents document data.
public enum SBJSemanticReadResult: Sendable, Equatable {
    public enum State: String, Sendable {
        case unset, inactive, missing, empty
    }

    public enum KeyAction: String, Sendable {
        case insert, replace
    }

    public struct MemberKey: Sendable, Equatable {
        public let key: String
        public let title: String?
    }

    public struct CollectionKeys: Sendable, Equatable {
        public let members: [MemberKey]
        public let unaddressableCount: Int
    }

    public struct MemberRequest: Sendable, Equatable {
        public let action: KeyAction
        public let keyPosition: Int
        public let available: CollectionKeys
        public let reason: String
    }

    public struct ReadValue: Sendable, Equatable {
        public let value: SBJSemanticValue
        public let title: String
        public let state: State?
        public let count: Int?
        public let memberCount: Int?
    }

    public struct Count: Sendable, Equatable {
        public let title: String
        public let count: Int
        public let memberCount: Int?
        public let state: State?
    }

    public enum Child: Sendable, Equatable {
        case field(title: String)
        case member(key: String, title: String?, ordinal: Int?, ambiguous: Bool)
    }

    public struct Children: Sendable, Equatable {
        public let title: String
        public let members: [Child]
        public let total: Int
        public let nextOffset: Int?
        public let state: State?
        public let memberCount: Int?
    }

    case value(ReadValue)
    case keys(CollectionKeys)
    case memberRequired(MemberRequest)
    case status(State)
    case error(String)
    case description(SBJSemanticValue)
    // Deterministic semantic inspection operations.
    case count(Count)
    case children(Children)
}

extension SBJSemanticReadResult {
    /// Tool output is a native String (PromptRepresentable). No JSON encoding,
    /// GeneratedContent construction or model-generated result schema is needed.
    var promptText: String { renderPrompt(valueEncoder: Self.render) }

    public func renderPrompt(valueEncoder: (SBJSemanticValue) -> String) -> String {
        switch self {
        case .value(let read):
            if read.state == .unset { return "status: unset" }
            return "value: " + valueEncoder(read.value) + (read.state.map { "\nstatus: " + $0.rawValue } ?? "")
        case .keys(let available): return Self.renderKeys(available, valueEncoder: valueEncoder)
        case .memberRequired(let request):
            return "memberRequired: {action: \(request.action.rawValue), position: \(request.keyPosition)}\n" + Self.renderKeys(request.available, valueEncoder: valueEncoder)
        case .status(let state): return "status: " + state.rawValue
        case .error(let message): return "error: " + Self.quoted(message)
        case .description(let data): return "description: " + valueEncoder(data)
        case .count(let count):
            return "count: \(count.count)" + (count.memberCount.map { "\nmemberCount: \($0)" } ?? "") + (count.state.map { "\nstatus: " + $0.rawValue } ?? "")
        case .children: return "error: " + Self.quoted(SBJSemanticMessages.unsupportedOperation)
        }
    }

    private static func renderKeys(_ available: CollectionKeys, valueEncoder: (SBJSemanticValue) -> String) -> String {
        let members = available.members.map { member -> SBJSemanticValue in
            if let title = member.title { return .object(["key": .text(member.key), "title": .text(title)]) }
            return .text(member.key)
        }
        return "keys: " + valueEncoder(.array(members)) + (available.unaddressableCount > 0 ? "\nunaddressable: \(available.unaddressableCount)" : "")
    }

    static func render(_ value: SBJSemanticValue) -> String {
        switch value {
        case .null: return "null"
        case .bool(let value): return String(value)
        case .signed(let value): return String(value)
        case .unsigned(let value): return String(value)
        case .number(let value): return value.isFinite ? String(value) : quoted(String(value))
        case .decimal(let value):
            let decimal = NSDecimalNumber(decimal: value)
            return decimal == .notANumber ? quoted(decimal.stringValue) : decimal.stringValue
        case .text(let value): return quoted(value)
        case .array(let values): return "[" + values.map(render).joined(separator: ",") + "]"
        case .object(let fields):
            return "{" + fields.sorted { $0.key < $1.key }.map { quoted($0.key) + ": " + render($0.value) }.joined(separator: ", ") + "}"
        }
    }

    private static func quoted(_ value: String) -> String {
        var result = "\""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\\": result += "\\\\"
            case "\"": result += "\\\""
            case "\n": result += "\\n"
            case "\r": result += "\\r"
            case "\t": result += "\\t"
            default:
                if CharacterSet.controlCharacters.contains(scalar) || CharacterSet.newlines.contains(scalar) {
                    result += (scalar.value <= 0xFFFF ? String(format: "\\u%04X", scalar.value) : String(format: "\\U%08X", scalar.value))
                } else { result.unicodeScalars.append(scalar) }
            }
        }
        return result + "\""
    }
}
