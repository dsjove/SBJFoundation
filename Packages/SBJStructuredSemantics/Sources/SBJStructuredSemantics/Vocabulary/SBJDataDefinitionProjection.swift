import SBJLocalization
import SBJStructure

/// Static vocabulary independent of the evidence encoding and live document.
/// A name is a declared primary name, never a runtime member identity.
public struct SBJProjectedDataDefinition: Sendable {
    public struct Entry: Sendable {
        public let title: String
        public let aliases: [String]
        public let summary: String?
        public let description: String?
        public let children: [Entry]
        /// Virtual collection slots are meaningful only in a structural representation.
        public let isStructuralSlot: Bool

        public init(title: String, aliases: [String], summary: String?, description: String?, children: [Entry], isStructuralSlot: Bool) {
            self.title = title
            self.aliases = aliases
            self.summary = summary
            self.description = description
            self.children = children
            self.isStructuralSlot = isStructuralSlot
        }
    }

    public let entries: [Entry]
    public let options: SBJDataDefinitionOptions
    public let isCatalogTruncated: Bool

    public init(entries: [Entry], options: SBJDataDefinitionOptions, isCatalogTruncated: Bool) {
        self.entries = entries
        self.options = options
        self.isCatalogTruncated = isCatalogTruncated
    }

    public var termCount: Int {
        var titles: Set<String> = []
        func collect(_ entry: Entry) {
            if options.structural || !entry.isStructuralSlot { titles.insert(entry.title) }
            entry.children.forEach(collect)
        }
        entries.forEach(collect)
        return titles.count
    }
}

private struct SBJDataDefinitionProjection {
    typealias Entry = SBJProjectedDataDefinition.Entry
    let declarations: [SBJStructuralSemanticDeclaration]
    let options: SBJDataDefinitionOptions

    private func entry(title: String, meaning: SBJNomenclature?, children: [Entry], slot: Bool) -> Entry {
        let aliases = options.aliases ? Array(Set((meaning?.aliases ?? []).filter { !$0.isEmpty && $0 != title })).sorted() : []
        let summary = options.summary ? meaning?.summary.flatMap { $0.isEmpty ? nil : $0 } : nil
        let description = options.description ? meaning?.details.flatMap { $0.isEmpty ? nil : $0 } : nil
        return .init(title: title, aliases: aliases, summary: summary, description: description,
                     children: children, isStructuralSlot: slot)
    }

    var projected: SBJProjectedDataDefinition {
        let byPath = Dictionary(uniqueKeysWithValues: declarations.map { ($0.path, $0) })
        var children: [SBJDeclarationPath: [SBJStructuralSemanticDeclaration]] = [:]
        for declaration in declarations where !declaration.path.isEmpty {
            var parent = Array(declaration.path.dropLast())
            while !parent.isEmpty && byPath[parent] == nil { parent.removeLast() }
            children[parent, default: []].append(declaration)
        }
        func visit(_ declaration: SBJStructuralSemanticDeclaration) -> [Entry] {
            let descendants = children[declaration.path] ?? []
            var direct = descendants.filter {
                if case .enumPayload? = $0.path.last { return false }
                return true
            }.flatMap(visit)
            // Enum cases are optional static vocabulary, never the selected runtime case.
            // Retain declared payload fields even when case labels are omitted.
            for item in declaration.cases {
                let payloads = descendants.filter {
                    if case .enumPayload(let caseName, _)? = $0.path.last { return caseName == item.sourceName }
                    return false
                }.flatMap(visit)
                if options.enumValues {
                    direct.append(entry(title: item.primaryName, meaning: item.nomenclature, children: payloads, slot: false))
                } else {
                    direct += payloads
                }
            }
            // A custom catalog may lack a case descriptor. Preserve its payloads
            // rather than silently discarding static declarations.
            direct += descendants.filter {
                if case .enumPayload(let caseName, _)? = $0.path.last {
                    return !declaration.cases.contains { $0.sourceName == caseName }
                }
                return false
            }.flatMap(visit)
            // Optional wrappers carry the same name as their parent; do not duplicate it.
            if case .optionalMember? = declaration.path.last { return direct }
            let slot: Bool
            switch declaration.path.last {
            case .member?, .dictionaryKey?, .dictionaryValue?: slot = true
            default: slot = false
            }
            return [entry(title: declaration.primaryName, meaning: slot ? nil : declaration.nomenclature,
                          children: direct, slot: slot)]
        }
        let entries = byPath[[]].map(visit) ?? []
        return .init(entries: entries, options: options, isCatalogTruncated: declarations.contains(where: \.truncated))
    }
}

public extension SBJStructuralSemanticCatalog {
    /// Select static terminology without accessing an instance.
    func dataDefinition(options: SBJDataDefinitionOptions) -> SBJProjectedDataDefinition {
        SBJDataDefinitionProjection(declarations: declarations, options: options).projected
    }
}
