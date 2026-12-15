/// A selected definition of a term, independent of its ownership location.
public extension SBJProjectedDataDefinition {
    struct Meaning: Sendable, Equatable {
        public let summary: String?
        public let description: String?
        public let aliases: [String]

        fileprivate var isEmpty: Bool { summary == nil && description == nil }

        fileprivate func sameDefinition(as other: Self) -> Bool {
            summary == other.summary && description == other.description
        }

        fileprivate func compatible(with other: Self) -> Bool {
            (summary == nil || other.summary == nil || summary == other.summary) &&
            (description == nil || other.description == nil || description == other.description)
        }

        fileprivate func merged(with other: Self) -> Self {
            .init(summary: summary ?? other.summary, description: description ?? other.description,
                  aliases: Set(aliases).union(other.aliases).sorted())
        }
    }

    /// A literal primary name and its distinct selected meanings. Common aliases
    /// are not attributed to any particular meaning when definitions conflict.
    struct Term: Sendable, Equatable {
        public let title: String
        public let commonAliases: [String]
        public let definitions: [Meaning]
    }

    /// Flat terminology projection. Deliberately discards ownership locations;
    /// use `entries` for the original hierarchy and `isCatalogTruncated` for
    /// completeness. Definition equality uses selected attributes, not inference.
    var terminology: [Term] {
        var terms: [String: [Meaning]] = [:]
        func collect(_ entry: Entry) {
            if !entry.isStructuralSlot {
                let meaning = Meaning(summary: entry.summary, description: entry.description,
                                      aliases: Set(entry.aliases).sorted())
                if let index = terms[entry.title]?.firstIndex(where: { $0.sameDefinition(as: meaning) }) {
                    terms[entry.title]![index] = terms[entry.title]![index].merged(with: meaning)
                } else {
                    terms[entry.title, default: []].append(meaning)
                }
            }
            entry.children.forEach(collect)
        }
        entries.forEach(collect)
        return terms.keys.sorted().map { title in
            consolidatedTerm(title: title, meanings: terms[title]!)
        }
    }

    private func consolidatedTerm(title: String, meanings: [Meaning]) -> Term {
        let common = meanings.filter(\.isEmpty).reduce(into: Set<String>()) { $0.formUnion($1.aliases) }
        let defined = meanings.filter { !$0.isEmpty }
        // Merge compatible incomplete definitions only if they do not bridge
        // distinct meanings. Identical compatibility neighborhoods establish
        // mutually unambiguous groups without interpreting the text.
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
        if grouped.count == 1 {
            return .init(title: title, commonAliases: [], definitions: [grouped[0].merged(with:
                .init(summary: nil, description: nil, aliases: common.sorted()))])
        }
        return .init(title: title, commonAliases: common.sorted(), definitions: grouped)
    }
}
