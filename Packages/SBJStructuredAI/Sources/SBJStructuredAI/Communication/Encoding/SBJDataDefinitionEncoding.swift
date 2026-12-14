/// Encode the projected definition as a dictionary or a hierarchy. The
/// selected structural encoder owns the concrete representation (e.g. YAML).
extension SBJProjectedDataDefinition {
    private struct Meaning: Equatable {
        let summary: String?
        let description: String?
        var aliases: Set<String>

        var isEmpty: Bool { summary == nil && description == nil }

        func sameDefinition(as other: Self) -> Bool {
            summary == other.summary && description == other.description
        }

        func compatible(with other: Self) -> Bool {
            (summary == nil || other.summary == nil || summary == other.summary) &&
            (description == nil || other.description == nil || description == other.description)
        }

        func merged(with other: Self) -> Self {
            .init(summary: summary ?? other.summary, description: description ?? other.description,
                  aliases: aliases.union(other.aliases))
        }

        var aliasNode: SBJEncodingNode { .array(aliases.sorted().map(SBJEncodingNode.string)) }

        func fields(options: SBJAIDataDefinition) -> [String: SBJEncodingNode] {
            var result: [String: SBJEncodingNode] = [:]
            if options.aliases && !aliases.isEmpty { result["aliases"] = aliasNode }
            if let summary { result["summary"] = .string(summary) }
            if let description { result["description"] = .string(description) }
            return result
        }

        func node(options: SBJAIDataDefinition) -> SBJEncodingNode {
            if isEmpty { return options.aliases && !aliases.isEmpty ? aliasNode : .null }
            return .object(fields(options: options))
        }
    }

    var encodingNode: SBJEncodingNode {
        if options.structural {
            // A list preserves same-title siblings rather than overwriting a mapping key.
            func encode(_ entry: Entry) -> SBJEncodingNode {
                let meaning = Meaning(summary: entry.summary, description: entry.description, aliases: Set(entry.aliases))
                guard !entry.children.isEmpty else { return .object([entry.title: meaning.node(options: options)]) }
                var fields = meaning.fields(options: options)
                fields["children"] = .array(entry.children.map(encode))
                return .object([entry.title: .object(fields)])
            }
            if entries.count == 1, let root = entries.first { return encode(root) }
            return .array(entries.map(encode))
        }

        var terms: [String: [Meaning]] = [:]
        func collect(_ entry: Entry) {
            if !entry.isStructuralSlot {
                let meaning = Meaning(summary: entry.summary, description: entry.description, aliases: Set(entry.aliases))
                if let index = terms[entry.title]?.firstIndex(where: { $0.sameDefinition(as: meaning) }) {
                    terms[entry.title]![index] = terms[entry.title]![index].merged(with: meaning)
                } else {
                    terms[entry.title, default: []].append(meaning)
                }
            }
            entry.children.forEach(collect)
        }
        entries.forEach(collect)
        return .object(terms.mapValues(dictionaryEntry))
    }

    private func dictionaryEntry(_ meanings: [Meaning]) -> SBJEncodingNode {
        let common = meanings.filter(\.isEmpty).reduce(into: Set<String>()) { $0.formUnion($1.aliases) }
        let defined = meanings.filter { !$0.isEmpty }
        // Compatible incomplete definitions may merge only when they do not
        // bridge distinct meanings. Identical compatibility sets give mutually
        // unambiguous groups; no semantic similarity or text interpretation.
        let neighborhoods = defined.map { meaning in
            Set(defined.indices.filter { meaning.compatible(with: defined[$0]) })
        }
        var grouped: [Meaning] = []
        var visited: Set<Int> = []
        for index in defined.indices where !visited.contains(index) {
            let compatible = defined.indices.filter { neighborhoods[$0] == neighborhoods[index] }
            var merged = defined[index]
            for other in compatible where other != index { merged = merged.merged(with: defined[other]) }
            visited.formUnion(compatible)
            grouped.append(merged)
        }
        if grouped.isEmpty {
            return Meaning(summary: nil, description: nil, aliases: common).node(options: options)
        }
        if grouped.count == 1 {
            var meaning = grouped[0]
            meaning.aliases.formUnion(common)
            return meaning.node(options: options)
        }
        // Aliases from an undefined occurrence apply to the word, not an
        // arbitrarily chosen meaning, when there are conflicting definitions.
        var fields: [String: SBJEncodingNode] = ["definitions": .array(grouped.map { $0.node(options: options) })]
        if options.aliases && !common.isEmpty { fields["aliases"] = .array(common.sorted().map(SBJEncodingNode.string)) }
        return .object(fields)
    }
}
