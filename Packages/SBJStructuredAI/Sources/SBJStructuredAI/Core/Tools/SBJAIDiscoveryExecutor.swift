import Foundation

/// Discovery pages are bounded independently of the selected schema encoding.
/// Architecture: Deterministic structural knowledge boundary: supply
/// declarations, relationships, nomenclature and members requested through
/// explicit addresses, with completeness/continuation. Do not interpret human or
/// model prose.
struct SBJAIDiscoveryExecutor: Sendable {
    let context: SBJAIToolContext

    struct Declaration: Codable, Sendable {
        let path: [String]
        let memberPositions: [Int]
        let kind: String
        let aliases: [String]
        let descriptions: [String]
        let optionalDepth: Int?
        let writable: Bool?
        let typeName: String?
        let childCount: Int
        let metadataPartial: Bool

        init(entry: SBJAISemanticIndex.Entry, childCount: Int, compact: Bool) {
            path = entry.path
            memberPositions = entry.memberPositions
            kind = entry.kind
            aliases = entry.aliases
            descriptions = compact ? [] : entry.descriptions.prefix(1).map { String($0.prefix(160)) }
            optionalDepth = entry.declaration?.optionalDepth
            writable = entry.declaration?.isWritable
            typeName = entry.declaredTypeName
            self.childCount = childCount
            metadataPartial = true
        }
    }
    struct Member: Codable, Sendable {
        let key: String
        let title: String?
    }
    struct Page<Item: Codable & Sendable>: Codable, Sendable {
        let items: [Item]
        let total: Int
        let nextOffset: Int?
        let unaddressable: Int?
        let path: [String]
        /// The requested static declaration, absent for root or live member pages.
        let parent: Declaration?
    }

    @concurrent
    func structure(path: [String], offset: Int) async throws -> String {
        try Task.checkCancellation()
        guard await context.isCurrent() else { return failure(SBJAINativeToolGuidance.staleToolResult) }
        guard offset >= 0 else { return failure("Offset must be nonnegative.") }
        let index = context.snapshot.semanticIndex
        let entries = index.entries
        let canonical: [String]
        if path.isEmpty || entries.contains(where: { $0.path == path }) {
            canonical = path
        } else {
            let folded = path.map(Self.fold)
            let matches = Set(entries.filter { $0.path.map(Self.fold) == folded }.map(\.path))
            guard matches.count == 1, let match = matches.first else {
                return failure(matches.isEmpty ? "Unknown declaration template; use findPaths or discoverStructure from root." : "Ambiguous declaration template; use exact returned path.")
            }
            canonical = match
        }
        let children = index.children(of: canonical)
        let childCounts = children.map { index.children(of: $0.path).count }
        let parentEntry = entries.first { $0.path == canonical }
        let items = zip(children, childCounts).map { Declaration(entry: $0.0, childCount: $0.1, compact: false) }
        let compactItems = zip(children, childCounts).map { Declaration(entry: $0.0, childCount: $0.1, compact: true) }
        let parent = parentEntry.map { Declaration(entry: $0, childCount: children.count, compact: false) }
        let compactParent = parentEntry.map { Declaration(entry: $0, childCount: children.count, compact: true) }
        return try await page(items, path: canonical, parent: parent, compactItems: compactItems,
                              compactParent: compactParent, offset: offset, unaddressable: nil)
    }

    @concurrent
    func members(path: [String], query: String, offset: Int) async throws -> String {
        try Task.checkCancellation()
        guard await context.isCurrent() else { return failure(SBJAINativeToolGuidance.staleToolResult) }
        guard offset >= 0, query.utf8.count <= 2048 else { return failure("Invalid offset or query too long.") }
        let result: SBJSemanticReadResult
        do { result = try context.snapshot.modelQuery(.keys, stringKeyPath: path) }
        catch { return failure(error.localizedDescription) }
        guard case .keys(let keys) = result else {
            // Do not return an unbounded memberRequired key list through discovery.
            if case .memberRequired = result { return failure("Resolve the parent collection member first.") }
            return context.structuralEncoding.encodeReadResult(result)
        }
        // Model-supplied literal identifier/title substring, not a natural-language concept.
        let needle = Self.fold(query)
        let items = keys.members.filter {
            needle.isEmpty || Self.fold($0.key).contains(needle) || Self.fold($0.title ?? "").contains(needle)
        }.map { Member(key: $0.key, title: $0.title) }
        return try await page(items, path: path, parent: nil, compactItems: nil, compactParent: nil, offset: offset, unaddressable: keys.unaddressableCount)
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private func failure(_ text: String) -> String { context.structuralEncoding.encodeReadResult(.error(text)) }

    @concurrent
    private func page<Item: Codable & Sendable>(_ items: [Item], path: [String], parent: Declaration?, compactItems: [Item]?,
                                               compactParent: Declaration?, offset: Int, unaddressable: Int?) async throws -> String {
        let start = min(offset, items.count)
        let maximum = min(20, items.count - start)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let capacity: Int?
        do { capacity = try await context.contextCapacity() }
        catch is CancellationError { throw CancellationError() }
        catch { capacity = nil }
        // If even a single detailed declaration cannot fit, try the same
        // structural page without description excerpts. Identifiers, type,
        // aliases, relationships, totals and continuation remain intact.
        var variants: [(items: [Item], parent: Declaration?)] = [(items, parent)]
        if let compactItems { variants.append((compactItems, compactParent)) }
        for variant in variants {
            for count in stride(from: maximum, through: maximum == 0 ? 0 : 1, by: -1) {
                try Task.checkCancellation()
                let end = start + count
                let result = Page(items: Array(variant.items[start..<end]), total: items.count,
                                  nextOffset: end < items.count ? end : nil, unaddressable: unaddressable, path: path, parent: variant.parent)
                let text = String(decoding: try encoder.encode(result), as: UTF8.self)
                guard text.utf8.count <= 4096 else { continue }
                if let capacity {
                    let tokens: Int?
                    do { tokens = try await context.tokenCount(text) }
                    catch is CancellationError { throw CancellationError() }
                    catch { tokens = nil }
                    if let tokens, tokens > max(1, capacity / 20) { continue }
                }
                try Task.checkCancellation()
                guard await context.isCurrent() else { return failure(SBJAINativeToolGuidance.staleToolResult) }
                return text
            }
        }
        return failure(SBJAINativeToolGuidance.resultTooLarge)
    }
}
