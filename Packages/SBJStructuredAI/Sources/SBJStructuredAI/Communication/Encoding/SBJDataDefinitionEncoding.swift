import SBJStructuredSemantics

/// Encode the selected projection. Consolidation and hierarchy semantics are
/// supplied by the authoritative consumer-independent projection.
extension SBJProjectedDataDefinition {
    var encodingNode: SBJEncodingNode {
        if options.structural {
            // A list preserves same-title siblings rather than overwriting a mapping key.
            func encode(_ entry: Entry) -> SBJEncodingNode {
                guard !entry.children.isEmpty else {
                    return .object([entry.title: meaningNode(summary: entry.summary, description: entry.description, aliases: entry.aliases)])
                }
                var fields = meaningFields(summary: entry.summary, description: entry.description, aliases: entry.aliases)
                fields["children"] = .array(entry.children.map(encode))
                return .object([entry.title: .object(fields)])
            }
            if entries.count == 1, let root = entries.first { return encode(root) }
            return .array(entries.map(encode))
        }
        return .object(Dictionary(uniqueKeysWithValues: terminology.map { term in
            (term.title, termNode(term))
        }))
    }

    private func meaningFields(summary: String?, description: String?, aliases: [String]) -> [String: SBJEncodingNode] {
        var fields: [String: SBJEncodingNode] = [:]
        if options.aliases && !aliases.isEmpty { fields["aliases"] = .array(aliases.map(SBJEncodingNode.string)) }
        if let summary { fields["summary"] = .string(summary) }
        if let description { fields["description"] = .string(description) }
        return fields
    }

    private func meaningNode(summary: String?, description: String?, aliases: [String]) -> SBJEncodingNode {
        let fields = meaningFields(summary: summary, description: description, aliases: aliases)
        if summary == nil && description == nil { return fields["aliases"] ?? .null }
        return .object(fields)
    }

    private func termNode(_ term: Term) -> SBJEncodingNode {
        if term.definitions.isEmpty {
            return meaningNode(summary: nil, description: nil, aliases: term.commonAliases)
        }
        if term.definitions.count == 1, let meaning = term.definitions.first {
            return meaningNode(summary: meaning.summary, description: meaning.description, aliases: meaning.aliases)
        }
        var fields: [String: SBJEncodingNode] = ["definitions": .array(term.definitions.map {
            meaningNode(summary: $0.summary, description: $0.description, aliases: $0.aliases)
        })]
        if options.aliases && !term.commonAliases.isEmpty {
            fields["aliases"] = .array(term.commonAliases.map(SBJEncodingNode.string))
        }
        return .object(fields)
    }
}
