import Foundation

/// Representation tree, separate from the canonical language. Number lexemes
/// preserve exact integers and decimals without a Double round trip.
indirect enum SBJEncodingNode: Equatable, Sendable {
    case null, boolean(Bool), number(String), string(String)
    case array([Self]), object([String: Self])

    static func integer<T: BinaryInteger>(_ value: T) -> Self { .number(String(value)) }
    static func list<T>(_ values: [T], _ encode: (T) -> Self) -> Self { .array(values.map(encode)) }
    static func optional<T>(_ value: T?, _ encode: (T) -> Self) -> Self { value.map(encode) ?? .null }
    static func tag(_ kind: String, _ fields: [String: Self]) -> Self {
        .object(fields.merging(["kind": .string(kind)]) { _, new in new })
    }
    var isComposite: Bool {
        switch self { case .array(let a): !a.isEmpty; case .object(let o): !o.isEmpty; default: false }
    }
    var flow: String {
        switch self {
        case .null: "null"
        case .boolean(let value): value ? "true" : "false"
        case .number(let value): value
        case .string(let value): Self.quote(value)
        case .array(let values): "[" + values.map(\.flow).joined(separator: ", ") + "]"
        case .object(let fields): "{" + fields.keys.sorted().map { Self.quote($0) + ": " + fields[$0]!.flow }.joined(separator: ", ") + "}"
        }
    }
    private static func quote(_ value: String) -> String {
        // JSON double-quoted strings are valid YAML 1.2 quoted scalars.
        var result = "\""
        for scalar in value.unicodeScalars {
            switch scalar.value {
            case 34: result += "\\\""
            case 92: result += "\\\\"
            case 0...31, 127...159, 0x2028, 0x2029: result += String(format: "\\u%04X", scalar.value)
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }
}
