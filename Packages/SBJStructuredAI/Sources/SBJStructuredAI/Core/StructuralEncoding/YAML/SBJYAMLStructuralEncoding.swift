import Foundation

public struct SBJYAMLStructuralEncoding: SBJStructuralEncoding {
    public let useAnchors: Bool
    public let includeDocumentInInstructions: Bool
    public init(useAnchors: Bool = true, includeDocumentInInstructions: Bool = false) {
        self.useAnchors = useAnchors
        self.includeDocumentInInstructions = includeDocumentInInstructions
    }
    public var name: String { useAnchors ? "YAML with anchors" : "YAML" }
    public let structureHeading = "─── yaml ───"
    public var schemaInstructions: String {
        "The YAML document mapping defines the schema. Indentation defines children. Tags before keys describe containers: a array, d dictionary, s set, o optional. Compound tags are outermost first. Comments list alternative field names and abbreviations. Fields without children are leaves." + (useAnchors ? " The anchors mapping labels reusable field bodies by representative Swift type; labels are not paths. Resolve nested anchor references at each reference location; tags and comments there belong to that field." : "")
    }
    public let keyPathInstructions = "A key path runs from the document root to a field. Use exact declared names separated by commas. Omit the document root, tags, aliases and anchor names. Use * for each unspecified array or dictionary member. Quote keys containing delimiters; decode quotes for tool arguments. Only when key paths are requested, return matching paths in document order, one per line, without annotations. Match names and aliases. Return all matches unless the first is requested; return No match only if none exist."
    public let documentInstructions = "Read tool values and descriptions use YAML; quoted strings are data."
    public func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String {
        guard let root = snapshot.schemaRoot else { return "{}" }
        return encodeSchema(root)
    }
    // Flow YAML is also valid for the existing status/key/value tool envelope.
    public func encodeValue(_ value: SBJSemanticValue) -> String {
        SBJYAMLValueEncoder.flow(value)
    }
    public func encodeDocument(_ snapshot: SBJSemanticReadSnapshot) -> String {
        SBJYAMLValueEncoder.block(snapshot.documentValue)
    }

    public func encodeReadResult(_ result: SBJSemanticReadResult) -> String {
        switch result {
        case .value(let read) where read.state != .unset:
            return "value:\n" + SBJYAMLValueEncoder.block(read.value, depth: 1) + (read.state.map { "\nstatus: " + $0.rawValue } ?? "")
        case .description(let value):
            return "description:\n" + SBJYAMLValueEncoder.block(value, depth: 1)
        default:
            return result.renderPrompt(valueEncoder: encodeValue)
        }
    }

    func encodeSchema(_ root: SBJKeyPathSchema.Node) -> String {
        typealias Node = SBJKeyPathSchema.Node
        // Anchor identity is the emitted child structure, never Swift type identity.
        // The referencing field owns its name, tags and aliases.
        func normalized(_ node: Node) -> Node {
            Node(title: node.title.lowercased(), aliases: node.aliases.map { $0.lowercased() }, tags: node.tags, children: node.children.map(normalized))
        }
        func signature(_ node: Node) -> Node {
            Node(title: "", children: node.children.map(normalized))
        }
        var counts: [Node: Int] = [:]
        var order: [Node] = []
        var representativeNames: [Node: String] = [:]
        func count(_ node: Node) {
            // Postorder ensures nested anchors are defined before their users.
            node.children.forEach(count)
            guard !node.children.isEmpty else { return }
            let sig = signature(node)
            if counts[sig] == nil { order.append(sig) }
            if representativeNames[sig] == nil, let name = node.bodyTypeName, !name.isEmpty { representativeNames[sig] = name }
            counts[sig, default: 0] += 1
        }
        if useAnchors { root.children.forEach(count) }
        let reusable = order.filter { counts[$0, default: 0] > 1 }
        let anchors = Dictionary(uniqueKeysWithValues: reusable.enumerated().map { ($0.element, "s\($0.offset + 1)") })
        var lines: [String] = []
        func comment(_ node: Node) -> String {
            let aliases = node.aliases.map { alias -> String in
                let value = alias.lowercased()
                return value.contains(",") || value.contains("\n") || value.contains("\r") || value.contains("#") ? SBJYAMLValueEncoder.quote(value) : value
            }
            return aliases.isEmpty ? "" : " # " + aliases.joined(separator: ", ")
        }
        func emit(_ node: Node, key: String, depth: Int, define: String? = nil, isRoot: Bool = false) {
            let indent = String(repeating: "  ", count: depth)
            let prefix = indent + (node.tags.isEmpty ? "" : "!" + node.tags + " ") + key + ":"
            if !isRoot, define == nil, let anchor = anchors[signature(node)] {
                lines.append(prefix + " *" + anchor + comment(node))
                return
            }
            var properties = ""
            if let define { properties += " &" + define }
            lines.append(prefix + properties + comment(node))
            for child in node.children {
                emit(child, key: SBJYAMLValueEncoder.key(child.title.lowercased()), depth: depth + 1)
            }
        }
        if !reusable.isEmpty {
            lines.append("anchors:")
            var usedNames: Set<String> = []
            for node in reusable {
                guard let anchor = anchors[node] else { continue }
                let base = representativeNames[node] ?? anchor
                var label = base
                var suffix = 2
                while !usedNames.insert(label).inserted {
                    label = "\(base)_\(suffix)"
                    suffix += 1
                }
                emit(node, key: SBJYAMLValueEncoder.key(label), depth: 1, define: anchor)
            }
        }
        // Root is not an addressable field and its name is never emitted.
        emit(Node(title: "", tags: root.tags, children: root.children), key: "document", depth: 0, isRoot: true)
        return lines.joined(separator: "\n")
    }
}
