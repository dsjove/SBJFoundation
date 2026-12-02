import Foundation

/// Expanded structural path catalog.
extension SBJKeyPathSchema {
    private static func scalar(_ value: String) -> String {
        // Quote keys containing delimiters or unusual characters.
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
    /// Flat, fully expanded paths in document order, independent of live values.
    /// Each row carries the terminal key's tag and aliases; ancestor tags are
    /// represented by their own rows and by wildcard components in descendants.
    struct Entry: Sendable {
        let keys: [String]
        let tag: String
        let aliases: [String]
        var pathText: String { keys.map { $0 == "*" ? $0 : SBJKeyPathSchema.scalar($0) }.joined(separator: ", ") }
        var text: String { pathText + (tag.isEmpty ? "" : " !" + tag) + (aliases.isEmpty ? "" : " # " + aliases.map { $0.contains(",") || $0.contains("\n") || $0.contains("\r") ? SBJKeyPathSchema.scalar($0) : $0 }.joined(separator: ", ")) }
    }
    static func entries(_ root: Node) -> [Entry] {
        var result: [Entry] = []
        func visit(_ node: Node, parents: [String]) {
            let path = parents + [node.title.lowercased()]
            result.append(.init(keys: path, tag: node.tags, aliases: node.aliases.map { $0.lowercased() }))
            let members = node.tags.filter { $0 == "a" || $0 == "d" }.map { _ in "*" }
            for child in node.children { visit(child, parents: path + members) }
        }
        let members = root.tags.filter { $0 == "a" || $0 == "d" }.map { _ in "*" }
        for child in root.children { visit(child, parents: members) }
        return result
    }

}
