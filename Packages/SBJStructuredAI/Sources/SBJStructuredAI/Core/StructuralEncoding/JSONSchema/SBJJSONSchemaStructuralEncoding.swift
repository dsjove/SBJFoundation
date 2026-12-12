import Foundation

/// Compact JSON Schema (draft 2020-12) for the declared discovery projection.
/// Sets are presented as named dictionaries, not as their persistence representation.
public struct SBJJSONSchemaStructuralEncoding: SBJStructuralEncoding {
    public let useReferences: Bool
    public let includeDocumentInInstructions: Bool

    public init(useReferences: Bool = true, includeDocumentInInstructions: Bool = false) {
        self.useReferences = useReferences
        self.includeDocumentInInstructions = includeDocumentInInstructions
    }

    public let name = "JSON Schema"
    public let structureHeading = "─── json schema ───"
    public let schemaInstructions = """
        JSON Schema (draft 2020-12) describes fields, not current values. An empty schema leaves the value unspecified.
        properties contains field names; description lists field aliases. Fields not in required are optional.
        items describes array members; additionalProperties describes dictionary members. x-set marks a searchable set represented as a dictionary.
        anyOf with null denotes an optional wrapped value.
        Resolve $ref to the corresponding schema in $defs, including nested references. Neither schema keywords nor definition names are path components.
        """
    public let keyPathInstructions = """
        For schema key path questions only: match field names and aliases; return matching schema key paths, one per line in document order.
        Separate field names with periods, starting at the root properties.
        Use * for each array or dictionary member before a child field; omit set and optional components.
        Use canonical field names, not aliases. Quote components containing periods or other delimiters.
        Return No match only if none exist.
        """
    public let documentInstructions = ""

    public func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String {
        guard let root = snapshot.schemaRoot else { return "{}" }
        return encodeSchema(root)
    }

    public func encodeValue(_ value: SBJSemanticValue) -> String {
        SBJSemanticReadResult.render(value)
    }

    func encodeSchema(_ root: SBJKeyPathSchema.Node) -> String {
        typealias Node = SBJKeyPathSchema.Node
        // Definition identity depends on emitted children, not Swift type or reference-site metadata.
        func normalized(_ node: Node) -> Node {
            Node(title: node.title.lowercased(), aliases: node.aliases.map { $0.lowercased() },
                 tags: node.tags, children: node.children.map(normalized))
        }
        func signature(_ node: Node) -> Node {
            Node(title: "", children: node.children.map(normalized))
        }
        var counts: [Node: Int] = [:]
        var order: [Node] = []
        var names: [Node: String] = [:]
        func count(_ node: Node) {
            node.children.forEach(count)
            guard !node.children.isEmpty else { return }
            let sig = signature(node)
            if counts[sig] == nil { order.append(sig) }
            if names[sig] == nil, let name = node.bodyTypeName, !name.isEmpty { names[sig] = name }
            counts[sig, default: 0] += 1
        }
        if useReferences { root.children.forEach(count) }
        let candidates = order.filter { counts[$0, default: 0] > 1 }
        var labels: [Node: String] = [:]
        var used = Set<String>()
        for (index, sig) in candidates.enumerated() {
            // Restrict labels to URI-safe characters, avoiding JSON Pointer escaping.
            let fallback = "s\(index + 1)"
            let base = names[sig].map { name in
                String(name.unicodeScalars.map { scalar -> Character in
                    let v = scalar.value
                    return (65...90).contains(v) || (97...122).contains(v) || (48...57).contains(v) || v == 95
                        ? Character(String(scalar)) : "_"
                })
            } ?? fallback
            var label = base.isEmpty ? fallback : base
            let stem = label
            var suffix = 2
            while !used.insert(label).inserted { label = "\(stem)_\(suffix)"; suffix += 1 }
            labels[sig] = label
        }

        // Emit deterministic, whitespace-free JSON while retaining document field order.
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        func quote(_ text: String) -> String {
            // String encoding cannot fail with JSONEncoder.
            String(decoding: try! encoder.encode(text), as: UTF8.self)
        }
        typealias Fields = [(String, String)]
        func object(_ fields: Fields) -> String {
            "{" + fields.map { quote($0.0) + ":" + $0.1 }.joined(separator: ",") + "}"
        }
        func array(_ values: [String]) -> String { "[" + values.joined(separator: ",") + "]" }
        func aliases(_ node: Node) -> String {
            node.aliases.map { alias in
                let value = alias.lowercased()
                return value.contains(",") || value.contains("\n") || value.contains("\r") || value.contains("\"") ? quote(value) : value
            }.joined(separator: ", ")
        }

        func render(_ references: Set<Node>) -> String {
            var usedReferences = Set<Node>()
            func body(_ node: Node, allowReference: Bool) -> Fields {
                guard !node.children.isEmpty else { return [] }
                let sig = signature(node)
                if allowReference, references.contains(sig), let label = labels[sig] {
                    usedReferences.insert(sig)
                    return [("$ref", quote("#/$defs/" + label))]
                }
                let properties = node.children.map { child in
                    (child.title.lowercased(), object(field(child, property: true, allowReference: true)))
                }
                let required = node.children.filter { $0.tags.first != "o" }.map { quote($0.title.lowercased()) }
                var fields: Fields = [("type", quote("object")), ("properties", object(properties))]
                if !required.isEmpty { fields.append(("required", array(required))) }
                fields.append(("additionalProperties", "false"))
                return fields
            }
            func field(_ node: Node, property: Bool, allowReference: Bool) -> Fields {
                var fields = body(node, allowReference: allowReference)
                // The outer optional property wrapper is expressed by required.
                // Remaining optionals use anyOf, preserving their position even for unconstrained leaves.
                let tags = property && node.tags.first == "o" ? node.tags.dropFirst() : node.tags[...]
                for tag in tags.reversed() {
                    switch tag {
                    case "o": fields = [("anyOf", array([object(fields), object([("type", quote("null"))])]))]
                    case "a": fields = [("type", quote("array")), ("items", object(fields))]
                    case "d", "s":
                        fields = [("type", quote("object")), ("additionalProperties", object(fields))]
                        if tag == "s" { fields.append(("x-set", "true")) }
                    default: preconditionFailure("Unknown structural wrapper: \(tag)")
                    }
                }
                if !node.aliases.isEmpty { fields.append(("description", quote(aliases(node)))) }
                return fields
            }
            // Root is the schema itself, not an artificial document property.
            var fields = field(Node(title: "", tags: root.tags, children: root.children), property: false, allowReference: false)
            // Reverse postorder discovers references from parent definitions before their children.
            var definitions: Fields = []
            for sig in candidates.reversed() where usedReferences.contains(sig) {
                if let label = labels[sig] { definitions.append((label, object(body(sig, allowReference: false)))) }
            }
            if !definitions.isEmpty { fields.append(("$defs", object(Array(definitions.reversed())))) }
            return object(fields)
        }
        // Reuse only where it reduces the actual compact JSON byte count. A repeated
        // small body or a body already shared via a parent may be cheaper inline.
        var references = Set(candidates)
        var result = render(references)
        for candidate in candidates.reversed() {
            var trial = references
            trial.remove(candidate)
            let inline = render(trial)
            if inline.utf8.count <= result.utf8.count {
                references = trial
                result = inline
            }
        }
        let expanded = render([])
        return result.utf8.count < expanded.utf8.count ? result : expanded
    }
}
