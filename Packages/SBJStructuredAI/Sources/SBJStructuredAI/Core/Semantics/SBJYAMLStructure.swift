import Foundation

/// Standard YAML information hierarchy. Anchors are serialization-only.
enum SBJYAMLStructure {
    private struct Shape: Hashable {
        let tags: [String]
        let children: [Field]
        let sequence: Bool
    }
    private struct Field: Hashable {
        let name: String
        let aliases: [String]
        let shape: Shape
    }
    enum Kind: Sendable { case leaf, structure, array, set, dictionary }
    struct Node: Sendable {
        let title: String
        var aliases: [String] = []
        let kind: Kind
        let optional: Bool
        let children: [Node]
        var nested: Bool = false
    }
    private static func shape(_ node: Node) -> Shape {
        let tag: String? = switch node.kind {
        case .array: "!a"
        case .set: "!s"
        case .dictionary: "!d"
        default: nil
        }
        let fields = node.children.map { Field(name: $0.title, aliases: $0.aliases, shape: shape($0)) }
        let inner = Shape(tags: tag.map { [$0] } ?? [], children: fields, sequence: node.nested)
        if node.optional, tag != nil {
            return Shape(tags: ["!o"], children: [Field(name: "", aliases: [], shape: inner)], sequence: true)
        }
        return Shape(tags: node.optional ? ["!o"] : inner.tags, children: fields, sequence: node.nested)
    }
    private static func scalar(_ value: String) -> String {
        // Conservative plain keys, quoted otherwise. JSON string escaping is YAML-compatible.
        let lower = value.lowercased()
        if !value.isEmpty, value.first?.isLetter == true,
           value.allSatisfy({ $0.isLetter || $0.isNumber || $0 == " " || $0 == "_" }),
           value.last != " ", !["null", "true", "false", "yes", "no", "on", "off"].contains(lower) {
            return value
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
    }
    static func render(_ root: Node, rootWord: String, usesTemplates: Bool) -> String {
        let tree = shape(root)
        var counts: [Shape: Int] = [:]
        func count(_ shape: Shape) {
            if !shape.children.isEmpty {
                counts[shape, default: 0] += 1
                if usesTemplates, counts[shape, default: 0] > 1 { return }
            }
            for child in shape.children { count(child.shape) }
        }
        count(tree)
        var anchors: [Shape: String] = [:]
        var lines: [String] = []
        func emit(_ field: Field, depth: Int, sequence: Bool = false, comma: Bool = false) {
            let value = field.shape
            let indent = String(repeating: "  ", count: depth)
            let prefix = indent + (sequence ? "" : scalar(field.name) + ":")
            let comment = field.aliases.isEmpty ? "" : " # " + field.aliases.map(scalar).joined(separator: ", ")
            let suffix = comma ? "," : ""
            if usesTemplates, let anchor = anchors[value] {
                lines.append(prefix + (sequence ? "" : " ") + "*" + anchor + suffix + comment)
                return
            }
            var properties = value.tags
            if usesTemplates, counts[value, default: 0] > 1 {
                let anchor = String(anchors.count + 1)
                anchors[value] = anchor
                properties.append("&" + anchor)
            }
            let head = prefix + (properties.isEmpty ? "" : (sequence ? "" : " ") + properties.joined(separator: " "))
            if value.children.isEmpty {
                // Flow delimiters must be separated from a bare tag by whitespace.
                // A sequence member needs an explicit scalar if it has no tag.
                let leaf = sequence && properties.isEmpty ? "''" : (properties.isEmpty ? "" : " ")
                lines.append(head + leaf + suffix + comment)
                return
            }
            lines.append(head + (sequence && properties.isEmpty ? "" : " ") + (value.sequence ? "[" : "{") + comment)
            for (index, child) in value.children.enumerated() {
                emit(child, depth: depth + 1, sequence: value.sequence, comma: index < value.children.count - 1)
            }
            lines.append(indent + (value.sequence ? "]" : "}") + suffix)
        }
        emit(Field(name: rootWord.isEmpty ? "root" : rootWord, aliases: [], shape: tree), depth: 0)
        return lines.joined(separator: "\n")
    }
}
