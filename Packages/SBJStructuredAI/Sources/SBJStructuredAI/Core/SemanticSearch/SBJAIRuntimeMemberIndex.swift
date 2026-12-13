import Foundation

/// Request-local index of addressable collection members from an immutable snapshot.
/// It contains identities, not arbitrary scalar values. Declaration paths retain
/// their wildcards; concrete collection paths preserve enclosing member keys.
/// Architecture: Deterministic boundary: enumerate snapshot-bound identities and
/// realize explicit structured selections. Do not extract member names from human
/// expressions or free-form model concepts. Preserve enumeration and realization.
struct SBJAIRuntimeMemberIndex: Sendable {
    typealias Match = SBJAIInterpretationRequest.MemberCandidate

    private struct Identity: Sendable {
        let isArray: Bool
        let collectionPath: [String]
        let resolvedCollectionPath: [String]
        let key: String
        let title: String?
    }

    private let identities: [Identity]
    let completeCollections: Set<[String]>
    /// False when the bounded scan could not enumerate all collection identities.
    let isComplete: Bool
    var count: Int { identities.count }

    init(snapshot: SBJSemanticReadSnapshot) {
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
                identities += members.map { .init(isArray: entry.kind == "array", collectionPath: entry.path, resolvedCollectionPath: path, key: $0.key, title: $0.title) }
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

    /// Enumerated identities, not matches inferred from a human expression.
    var members: [Match] {
        identities.map { identity in
            .init(collectionPath: identity.collectionPath, resolvedCollectionPath: identity.resolvedCollectionPath,
                  key: identity.key, title: identity.title, matchesKey: false, matchesTitle: false)
        }
    }

    /// Recover the identities referred to by service-selected concrete addresses.
    func members(for candidates: [SBJAISemanticIndex.Candidate]) -> [Match] {
        members.filter { member in
            candidates.contains { candidate in
                candidate.path.starts(with: member.collectionPath + ["*"]) &&
                candidate.selectedPath.starts(with: member.resolvedCollectionPath + [member.key])
            }
        }
    }

    /// Bounded structural input for an optional AI service. No text-based prefilter.
    @concurrent
    func retrievalAddresses(index: SBJAISemanticIndex, strategy: any SBJAISemanticMatchingStrategy) async throws -> [SBJAISemanticIndex.Address] {
        guard !(strategy is SBJAINoSemanticMatching) else { return [] }
        try SBJAIGuidedDeadline.check()
        let result = addresses(matches: members, index: index)
        try SBJAIGuidedDeadline.check()
        return result
    }

    /// Historical references are candidate data, never a binding inferred from prose.
    /// Revalidate every retained address. Positional members cannot establish identity.
    struct History: Sendable {
        let references: [SBJAIInterpretationRequest.HistoricalAddress]
        let matches: [Match]
    }

    func history(conversation: SBJAIGuidedConversation, snapshot: SBJSemanticReadSnapshot) -> History {
        var result: [Match] = []
        var references: [SBJAIInterpretationRequest.HistoricalAddress] = []
        for turn in conversation.turns.reversed() where !turn.declarationPath.isEmpty && !turn.resolvedPath.isEmpty {
            let path = turn.declarationPath
            let address = turn.resolvedPath
            guard let entry = snapshot.guidedSemanticIndex.entries.first(where: { $0.path == path }),
                  path.count == address.count,
                  zip(path, address).allSatisfy({ $0.0 == "*" || $0.0 == $0.1 }) else {
                references.append(.init(turnID: turn.id, path: path, address: address, availability: .unavailable))
                continue
            }
            var current: [Match] = []
            var availability: SBJAIInterpretationRequest.HistoricalAddress.Availability = .current
            for position in entry.memberPositions {
                let offset = position - 1
                let key = address[offset]
                let parent = Array(address.prefix(offset))
                if key.hasPrefix("@"), Int(key.dropFirst()) != nil,
                   snapshot.guidedSemanticIndex.entries.contains(where: { $0.path == Array(path.prefix(offset)) && $0.kind == "array" }) { availability = .positional; break }
                guard key != "*", !key.isEmpty,
                      case .keys(let keys)? = try? snapshot.modelQuery(.keys, stringKeyPath: parent),
                      keys.members.filter({ $0.key == key }).count == 1,
                      let member = keys.members.first(where: { $0.key == key }) else { availability = .unavailable; break }
                current.append(.init(collectionPath: Array(path.prefix(offset)),
                    resolvedCollectionPath: parent, key: key, title: member.title, matchesKey: true, matchesTitle: false))
            }
            references.append(.init(turnID: turn.id, path: path, address: address, availability: availability))
            if availability == .current { for match in current where !result.contains(match) { result.append(match) } }
        }
        return .init(references: references, matches: result)
    }

    /// Realize only the paths beneath matching members, not the Cartesian
    /// product of every collection and declaration. Every bound slot becomes
    /// an ordinary key component and contributes the same name/alias evidence
    /// as a declared component. Remaining slots stay unresolved templates.
    func addresses(matches: [Match], index: SBJAISemanticIndex) -> [SBJAISemanticIndex.Address] {
        var result: [SBJAISemanticIndex.Address] = []
        var seen = Set<[String]>()
        let entriesByPath = Dictionary(grouping: index.entries, by: \.path)
        var titles: [[String]: String] = [:]
        for identity in identities {
            if let title = identity.title { titles[identity.resolvedCollectionPath + [identity.key]] = title }
        }
        for match in matches {
            for template in index.entries {
                if result.count >= 4096 || Task.isCancelled || (SBJAIGuidedDeadline.deadline.map { ContinuousClock.now >= $0 } ?? false) { return result }
                guard let path = match.realizing(template.path), seen.insert(path).inserted else { continue }
                let bound = template.memberPositions.filter { $0 <= match.collectionPath.count + 1 }
                let remaining = template.memberPositions.filter { !bound.contains($0) }
                var ancestors: [SBJAISemanticIndex.Component] = []
                var primary = template.primaryName
                var aliases = template.aliases
                var source = template.sourceName
                // Preserve the semantic path order for embedding for delegated retrieval. A realized key occupies exactly the same
                // position as a declared ancestor, not a supplemental hint.
                for position in 1...path.count {
                    let component = path[position - 1]
                    if bound.contains(position) {
                        let title = titles[Array(path.prefix(position))] ?? (position == match.collectionPath.count + 1 ? match.title : nil)
                        if position == path.count {
                            primary = component
                            aliases = [title].compactMap { $0 }.filter { $0 != component }
                            source = nil
                        } else {
                            ancestors.append(.init(primaryName: component, aliases: [title].compactMap { $0 }.filter { $0 != component }, sourceName: nil))
                        }
                    } else if position < path.count && !remaining.contains(position) {
                        let prefix = Array(template.path.prefix(position))
                        if let parent = entriesByPath[prefix]?.first {
                            ancestors.append(.init(primaryName: parent.primaryName, aliases: parent.aliases, sourceName: parent.sourceName))
                        } else { ancestors.append(.init(primaryName: component, aliases: [], sourceName: nil)) }
                    }
                }
                let entry = SBJAISemanticIndex.Entry(path: path, memberPositions: remaining, primaryName: primary,
                    aliases: aliases, sourceName: source, ancestorComponents: ancestors,
                    descriptions: template.descriptions, kind: template.kind, declaration: template.declaration)
                result.append(.init(template: template, entry: entry))
            }
        }
        return result
    }


}

extension SBJAIInterpretationRequest.MemberCandidate {
    /// Map a template to the address established by this snapshot match.
    func realizing(_ template: [String]) -> [String]? {
        let prefix = collectionPath + ["*"]
        guard template.starts(with: prefix) else { return nil }
        return resolvedCollectionPath + [key] + Array(template.dropFirst(prefix.count))
    }
}

