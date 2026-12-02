import Foundation

public struct SBJYAMLStructuralEncoding: SBJStructuralEncoding {
    public let useAnchors: Bool
    public let includeDocumentInInstructions: Bool
    public init(useAnchors: Bool = false, includeDocumentInInstructions: Bool = false) {
        self.useAnchors = useAnchors
        self.includeDocumentInInstructions = includeDocumentInInstructions
    }
    public var name: String { useAnchors ? "YAML with anchors" : "YAML" }
    public let structureHeading = "─── yaml ───"
    public var schemaInstructions: String {
        "The YAML document mapping is the declared schema, not instance data. Indentation defines children. Compound tags describe containers outermost first: a array, d dictionary, s set, o optional. Comments after # list alternative names, including abbreviations; they are semantic hints, not keys. Null marks a leaf, not its current value. " + (useAnchors ? "The anchors mapping defines reusable structures. Recursively expand aliases through their anchored definitions before selecting paths. The anchors mapping, anchor names and document mapping key are not path components. " : "The document mapping key is not a path component. ") + "Insert * after each array or dictionary container when describing an unspecified member."
    }
    public let keyPathInstructions = "Use exact declared field names in order; never invent, omit or rename fields. Match all relevant field names and aliases, including abbreviations. For key-path requests return matching root-relative comma-separated paths in document order, one per line, without annotations or explanations. Return all matches unless the first is requested. Quote keys with delimiters in path output; decode quoted keys when passing them to tools. Return No match if none."
    public let readInstructions = "For live questions use the read tools. Resolve unspecified members using readKeys or memberRequired results. Replace or insert the concrete returned member key; never guess. A set may require inserting a member even where the schema has no *. Use readDescription for metadata and readCollectionState for counts or optional presence. Never infer values from the schema."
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
        // An anchor must carry exactly the same tags, aliases and descendants.
        // Only the field name at the reference site may differ.
        func signature(_ node: Node) -> Node {
            Node(title: "", aliases: node.aliases, tags: node.tags, children: node.children)
        }
        var counts: [Node: Int] = [:]
        var order: [Node] = []
        func count(_ node: Node) {
            // Postorder ensures nested anchors are defined before their users.
            node.children.forEach(count)
            guard !node.children.isEmpty else { return }
            let sig = signature(node)
            if counts[sig] == nil { order.append(sig) }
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
        func emit(_ node: Node, key: String, depth: Int, define: String? = nil) {
            let indent = String(repeating: "  ", count: depth)
            let prefix = indent + key + ":"
            if define == nil, let anchor = anchors[signature(node)] {
                lines.append(prefix + " *" + anchor + comment(node))
                return
            }
            var properties = node.tags.isEmpty ? "" : " !" + node.tags
            if let define { properties += " &" + define }
            if node.children.isEmpty {
                lines.append(prefix + properties + " null" + comment(node))
            } else {
                lines.append(prefix + properties + comment(node))
                for child in node.children {
                    emit(child, key: SBJYAMLValueEncoder.key(child.title.lowercased()), depth: depth + 1)
                }
            }
        }
        if !reusable.isEmpty {
            lines.append("anchors:")
            for node in reusable {
                if let anchor = anchors[node] { emit(node, key: anchor, depth: 1, define: anchor) }
            }
        }
        // Root is not an addressable field and its name is never emitted.
        emit(Node(title: "", tags: root.tags, children: root.children), key: "document", depth: 0, define: nil)
        return lines.joined(separator: "\n")
    }
}
