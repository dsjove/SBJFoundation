import Foundation

/// Request-local index of addressable collection members from an immutable snapshot.
/// It contains identities, not arbitrary scalar values. Declaration paths retain
/// their wildcards; concrete collection paths preserve enclosing member keys.
public struct SBJAIRuntimeMemberIndex: Sendable {
    public struct Match: Codable, Sendable, Equatable {
        public let collectionPath: [String]
        public let resolvedCollectionPath: [String]
        public let key: String
        public let title: String?
        public let matchesKey: Bool
        public let matchesTitle: Bool
    }

    private struct Identity: Sendable {
        let collectionPath: [String]
        let resolvedCollectionPath: [String]
        let key: String
        let title: String?
    }

    private let identities: [Identity]
    let completeCollections: Set<[String]>
    /// False when the bounded scan could not enumerate all collection identities.
    public let isComplete: Bool
    public var count: Int { identities.count }

    public init(snapshot: SBJSemanticReadSnapshot) {
        // Process parents first. Cache keys for each concrete parent so nested
        // templates reuse the same resolver and never reconstruct dictionary keys.
        let collections = snapshot.semanticIndex.entries.filter {
            ["array", "set", "dictionary"].contains($0.kind)
        }.enumerated().sorted { a, b in
            a.element.path.count == b.element.path.count ? a.offset < b.offset : a.element.path.count < b.element.path.count
        }.map(\.element)
        var identities: [Identity] = []
        var cached: [[String]: [SBJSemanticReadResult.MemberKey]] = [:]
        var complete = true
        var completeCollections = Set<[String]>()
        var queries = 0
        let maxQueries = 4096
        let maxIdentities = 8192
        var visitedTemplates = Set<[String]>()
        for entry in collections {
            if Task.isCancelled || (SBJAIGuidedDeadline.deadline.map { ContinuousClock.now >= $0 } ?? false) || queries >= maxQueries || identities.count >= maxIdentities {
                complete = false
                break
            }
            guard visitedTemplates.insert(entry.path).inserted else { continue }
            var concrete: [[String]] = [[]]
            for (offset, component) in entry.path.enumerated() {
                if entry.memberPositions.contains(offset + 1) {
                    var expanded: [[String]] = []
                    for parent in concrete {
                        for member in cached[parent] ?? [] {
                            if expanded.count >= maxQueries { complete = false; break }
                            expanded.append(parent + [member.key])
                        }
                        if expanded.count >= maxQueries { break }
                    }
                    concrete = expanded
                } else {
                    concrete = concrete.map { $0 + [component] }
                }
                if concrete.isEmpty { break }
            }
            for path in concrete {
                if Task.isCancelled || (SBJAIGuidedDeadline.deadline.map { ContinuousClock.now >= $0 } ?? false) || queries >= maxQueries || identities.count >= maxIdentities {
                    complete = false
                    break
                }
                queries += 1
                guard case .keys(let keys)? = try? snapshot.modelQuery(.keys, stringKeyPath: path) else { continue }
                let remaining = maxIdentities - identities.count
                let members = Array(keys.members.prefix(remaining))
                if members.count != keys.members.count { complete = false }
                // Unaddressable members can share semantic titles with the
                // addressable members, so do not auto-bind from a partial index.
                if keys.unaddressableCount > 0 { complete = false }
                if members.count == keys.members.count && keys.unaddressableCount == 0 { completeCollections.insert(path) }
                cached[path] = members
                identities += members.map { .init(collectionPath: entry.path, resolvedCollectionPath: path, key: $0.key, title: $0.title) }
            }
        }
        self.identities = identities
        self.completeCollections = completeCollections
        isComplete = complete
    }

    @concurrent
    static func build(snapshot: SBJSemanticReadSnapshot) async throws -> Self {
        try SBJAIGuidedDeadline.check()
        let index = Self(snapshot: snapshot)
        try SBJAIGuidedDeadline.check()
        return index
    }

    /// Match whole, contiguous name/key phrases; a substring of a word is not
    /// a member match. Unnamed ordinal keys require their literal @n spelling.
    public func matches(_ expression: String) -> [Match] {
        let words = SBJAILexicalSemanticMatching.words(expression)
        func contains(_ value: String) -> Bool {
            let target = SBJAILexicalSemanticMatching.words(value)
            guard !target.isEmpty, target.count <= words.count else { return false }
            return (0...(words.count - target.count)).contains { offset in
                words[offset..<(offset + target.count)].elementsEqual(target)
            }
        }
        return identities.compactMap { identity in
            let ordinal = identity.key.hasPrefix("@") && Int(identity.key.dropFirst()) != nil
            func meaningful(_ name: String) -> Bool {
                !SBJAILexicalSemanticMatching.queryTerms(name).isEmpty &&
                    name.unicodeScalars.contains { CharacterSet.letters.contains($0) }
            }
            let keyMatch = ordinal ? expression.contains(identity.key) && contains(identity.key) : meaningful(identity.key) && contains(identity.key)
            let titleMatch = identity.title.map { title in
                // An unnamed array member receives a synthetic Item n label.
                !(ordinal && title == "Item " + String(identity.key.dropFirst())) && meaningful(title) && contains(title)
            } ?? false
            guard keyMatch || titleMatch else { return nil }
            return .init(collectionPath: identity.collectionPath, resolvedCollectionPath: identity.resolvedCollectionPath,
                         key: identity.key, title: identity.title, matchesKey: keyMatch, matchesTitle: titleMatch)
        }
    }

    /// Scope suggestions to the matched collection while keeping all independent
    /// declaration candidates available. Use remaining question terms to choose
    /// likely fields. A name-only follow-up can reuse a historical field template.
    func preferredPaths(expression: String, matches: [Match], index: SBJAISemanticIndex,
                        conversation: SBJAIGuidedConversation) -> [[String]] {
        guard !matches.isEmpty else { return [] }
        let names = matches.flatMap { match in
            (match.matchesKey ? [match.key] : []) + (match.matchesTitle ? [match.title].compactMap { $0 } : [])
        }
        let terms = SBJAILexicalSemanticMatching.queryTerms(expression)
            .subtracting(names.reduce(into: Set<String>()) { $0.formUnion(SBJAILexicalSemanticMatching.terms($1)) })
        let scoped = index.entries.filter { entry in
            matches.contains { entry.path.starts(with: $0.collectionPath + ["*"]) }
        }
        let ranked = scoped.enumerated().compactMap { offset, entry -> (Int, SBJAISemanticIndex.Entry, Double)? in
            let score = SBJAILexicalSemanticMatching.score(terms, entry: entry)
            return score > 0 ? (offset, entry, score) : nil
        }.sorted { lhs, rhs in
            if lhs.2 != rhs.2 { return lhs.2 > rhs.2 }
            if lhs.1.path.count != rhs.1.path.count { return lhs.1.path.count < rhs.1.path.count }
            return lhs.0 < rhs.0
        }
        let localMatch = scoped.contains { entry in
            let local = ([entry.primaryName] + entry.aliases).reduce(into: Set<String>()) {
                $0.formUnion(SBJAILexicalSemanticMatching.terms($1))
            }
            return !local.isDisjoint(with: terms)
        }
        let prior = conversation.preferredPaths.filter { path in scoped.contains { $0.path == path } }
        let likely = ranked.filter { $0.2 >= 0.25 }.prefix(8).map { $0.1.path }
        guard !likely.isEmpty || !prior.isEmpty else { return [] }
        let paths = (localMatch ? [] : prior) + likely + (localMatch ? prior : []) + matches.map(\.collectionPath)
        var seen = Set<[String]>()
        return Array(paths.filter { seen.insert($0).inserted }.prefix(12))
    }
}
