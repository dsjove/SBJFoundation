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
        let grammar = """
        document contains field names, not values.
        Indentation defines child fields.
        Tags: a array, d dictionary, s set, o optional; outermost first.
        Comments (#) list field aliases.
        """
        return useAnchors ? grammar + "\n" + """
        YAML aliases begin with * followed by an anchor identifier.
        Anchors begin with & followed by the same identifier and are defined under anchors.
        Treat the fields of the matching anchor as child fields of the field containing the YAML alias.
        Resolve nested YAML aliases the same way.
        Exclude YAML aliases, anchor identifiers and anchor type names from key paths.
        """ : grammar
    }

    public let keyPathInstructions = """
        For schema key path questions only: match field names and field aliases; return matching schema key paths, one per line in document order.
        Separate field names with periods, starting below document.
        Use * for each array or dictionary member before a child field; omit set and optional components.
        Use field names, not field aliases or tags.
        Quote components containing periods or other delimiters.
        Return No match only if none exist.
        """

    public let documentInstructions = ""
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
        emit(Node(title: "", tags: root.tags, children: root.children), key: "document", depth: 0, isRoot: true)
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
        return lines.joined(separator: "\n")
    }
}
