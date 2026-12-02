import Foundation

enum SBJYAMLValueEncoder {
    static func quote(_ value: String) -> String { SBJSemanticReadResult.render(.text(value)) }
    static func key(_ value: String) -> String {
        // Keep ordinary field labels compact; quote anything YAML could type or interpret.
        if !value.isEmpty, value.first?.isLetter == true, value.last != " ",
           value.allSatisfy({ $0.isLetter || $0.isNumber || $0 == " " || $0 == "_" }),
           !["null", "true", "false", "yes", "no", "on", "off", "y", "n"].contains(value.lowercased()) {
            return value
        }
        return quote(value)
    }
    static func flow(_ value: SBJSemanticValue) -> String {
        switch value {
        case .object(let fields): return "{" + fields.keys.sorted().map { quote($0) + ": " + flow(fields[$0]!) }.joined(separator: ", ") + "}"
        case .array(let values): return "[" + values.map(flow).joined(separator: ", ") + "]"
        default: return SBJSemanticReadResult.render(value)
        }
    }
    static func block(_ value: SBJSemanticValue, depth: Int = 0) -> String {
        let indent = String(repeating: "  ", count: depth)
        switch value {
        case .object(let fields) where !fields.isEmpty:
            return fields.keys.sorted().map { key in
                let child = fields[key]!
                return indent + quote(key) + ":" + (isBranch(child) ? "\n" + block(child, depth: depth + 1) : " " + flow(child))
            }.joined(separator: "\n")
        case .array(let values) where !values.isEmpty:
            return values.map { child in indent + "-" + (isBranch(child) ? "\n" + block(child, depth: depth + 1) : " " + flow(child)) }.joined(separator: "\n")
        default: return indent + flow(value)
        }
    }
    private static func isBranch(_ value: SBJSemanticValue) -> Bool {
        switch value { case .object(let fields): return !fields.isEmpty; case .array(let values): return !values.isEmpty; default: return false }
    }
}
