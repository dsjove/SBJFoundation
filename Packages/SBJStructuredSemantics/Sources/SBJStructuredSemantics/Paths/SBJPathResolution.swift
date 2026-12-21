import Foundation

/// A bounded structural search over the shared navigator. It visits actual
/// dependent branches, not a Cartesian product. Equivalent collection paths
/// accumulate directly in member tries; only the bounded grouped projection
/// is returned to the caller.
public struct SBJPathResolution {
    public struct Limits: Sendable {
        let visitedNodes: Int
        let matchingWork: Int
        let candidates: Int
        let memberKeysPerCandidate: Int

        public init(visitedNodes: Int, matchingWork: Int, candidates: Int, memberKeysPerCandidate: Int) {
            self.visitedNodes = visitedNodes
            self.matchingWork = matchingWork
            self.candidates = candidates
            self.memberKeysPerCandidate = memberKeysPerCandidate
        }

        // Structural work and evidence bounds.
        public static let standard = Self(visitedNodes: 10_000, matchingWork: 200_000, candidates: 8, memberKeysPerCandidate: 64)
    }

    private let navigation: SBJPathNavigation
    private let limits: Limits

    public init(navigation: SBJPathNavigation, limits: Limits) {
        self.navigation = navigation
        self.limits = limits
    }

    /// Fixed structural keys are never alternatives. Only actual collection
    /// member slots may be factored together.
    private enum Slot: Hashable {
        case key(String)
        case member
    }

    private struct GroupKey: Hashable {
        let shape: [Slot]
        let match: SBJPathMatch
        let resolved: Bool
    }

    private final class Members {
        var children: [String: Members] = [:]
        var terminal = false

        func insert(_ keys: [String]) {
            var node = self
            for key in keys {
                if let child = node.children[key] { node = child }
                else {
                    let child = Members()
                    node.children[key] = child
                    node = child
                }
            }
            node.terminal = true
        }
    }

    private final class Group {
        let key: GroupKey
        let members = Members()
        var complete: Bool
        init(key: GroupKey, complete: Bool) { self.key = key; self.complete = complete }
    }

    public func resolve(_ suppliedKeys: [String]) throws(SBJPathFailure.Reason) -> SBJResolutionResult {
        // A path request is a bounded sequence of literal keys, not arbitrary
        // text to tokenize. Keep recursive matching and traversal bounded.
        guard suppliedKeys.count <= 64, limits.visitedNodes > 0, limits.matchingWork > 0,
              limits.candidates > 0, limits.memberKeysPerCandidate > 0 else { throw .resourceLimit }
        let root = try navigation.root()
        // An optional leading root title is orientation, not an ownership
        // key. Remove only that occurrence before ranking relative paths.
        let keys: [String]
        if let first = suppliedKeys.first,
           SBJPathMatcher.comparisonKey(first.trimmingCharacters(in: .whitespacesAndNewlines)) ==
           SBJPathMatcher.comparisonKey(root.declaration.primaryName.trimmingCharacters(in: .whitespacesAndNewlines)) {
            keys = Array(suppliedKeys.dropFirst())
        } else { keys = suppliedKeys }
        if keys.isEmpty {
            guard let candidate = try? SBJResolutionCandidate(path: [], weight: 1, unmatchedKeys: [], resolved: true, complete: true) else { throw .unavailable }
            return .init(candidates: [candidate], unrecognizedKeys: [], searchComplete: true)
        }
        let matcher = SBJPathMatcher(keys: keys)
        let requested = Set(keys.map(SBJPathMatcher.comparisonKey))
        var recognized: Set<String> = []
        var groups: [GroupKey: Group] = [:]
        // Stable traversal order for equal-ranking candidates. No depth or
        // proximity score, case bonus, or collection-expansion penalty.
        var orderedGroups: [Group] = []
        var remainingNodes = limits.visitedNodes
        var remainingMatching = limits.matchingWork
        var complete = true
        var stopped = false
        var path: [String] = []
        var shape: [Slot] = []
        var memberKeys: [String] = []
        func record(_ match: SBJPathMatch, resolved: Bool, branchComplete: Bool) {
            let groupKey = GroupKey(shape: shape, match: match, resolved: resolved)
            let group: Group
            if let existing = groups[groupKey] { group = existing; group.complete = group.complete && branchComplete }
            else {
                group = Group(key: groupKey, complete: branchComplete)
                groups[groupKey] = group
                orderedGroups.append(group)
            }
            group.members.insert(memberKeys)
        }
        func visit(_ node: SBJPathNavigation.Node, resolved: Bool, branchComplete: Bool, member: Bool) {
            guard !stopped else { return }
            guard remainingNodes > 0 else { stopped = true; complete = false; return }
            remainingNodes -= 1
            let matchesEndpoint = path.last.map { requested.contains(SBJPathMatcher.comparisonKey($0)) } ?? false
            if matchesEndpoint, let key = path.last { recognized.insert(SBJPathMatcher.comparisonKey(key)) }
            // End at a supplied key. An expanded member is also a useful
            // partial candidate when an ancestor matched but a key did not.
            // Do not generate every unrelated descendant of a matching node.
            if matchesEndpoint || member {
                guard let match = matcher.match(path: path, remainingWork: &remainingMatching) else {
                    stopped = true; complete = false; return
                }
                if match.matchedCount > 0 && (matchesEndpoint || (member && !match.unmatchedIndices.isEmpty)) {
                    record(match, resolved: resolved, branchComplete: branchComplete)
                }
            }
            let children: SBJPathNavigation.Children
            do { children = try navigation.children(of: node) }
            catch { complete = false; return }
            if !children.complete { complete = false }
            let counts = Dictionary(grouping: children.entries, by: \.key).mapValues(\.count)
            for child in children.entries.sorted(by: { $0.key < $1.key }) {
                guard !stopped else { return }
                guard remainingNodes > 0 else { stopped = true; complete = false; return }
                // Collect known keys even if the value is currently missing.
                let folded = SBJPathMatcher.comparisonKey(child.key)
                if requested.contains(folded) { recognized.insert(folded) }
                path.append(child.key)
                shape.append(child.isCollectionMember ? .member : .key(child.key))
                if child.isCollectionMember { memberKeys.append(child.key) }
                let childResolved = resolved && children.complete && counts[child.key] == 1
                let childComplete = branchComplete && children.complete
                do {
                    let next = try navigation.descendForNavigation(to: child, from: node)
                    visit(next, resolved: childResolved, branchComplete: childComplete, member: child.isCollectionMember)
                } catch {
                    // An inaccessible branch does not establish absence or a
                    // concrete executable address. Retain a structural hint.
                    remainingNodes -= 1
                    complete = false
                    if requested.contains(folded) {
                        if let match = matcher.match(path: path, remainingWork: &remainingMatching), match.matchedCount > 0 {
                            record(match, resolved: false, branchComplete: false)
                        } else { stopped = true }
                    }
                }
                if child.isCollectionMember { memberKeys.removeLast() }
                shape.removeLast()
                path.removeLast()
            }
        }
        visit(root, resolved: true, branchComplete: true, member: false)
        // Coverage precedes weight, so even a completely reversed full match
        // outranks a partial match. A deterministic tie retains traversal order.
        let ranked = orderedGroups.enumerated().sorted { lhs, rhs in
            let a = lhs.element.key.match, b = rhs.element.key.match
            if a.matchedCount != b.matchedCount { return a.matchedCount > b.matchedCount }
            if a.weight != b.weight { return a.weight > b.weight }
            if lhs.element.key.resolved != rhs.element.key.resolved { return lhs.element.key.resolved }
            return lhs.offset < rhs.offset
        }
        if ranked.count > limits.candidates { complete = false }
        var candidates: [SBJResolutionCandidate] = []
        for item in ranked.prefix(limits.candidates) {
            let group = item.element
            var memberBudget = limits.memberKeysPerCandidate
            var groupComplete = group.complete && !stopped
            guard let components = project(group.key.shape[...], members: group.members, remaining: &memberBudget, complete: &groupComplete) else {
                complete = false; continue
            }
            let match = group.key.match
            let weight = (match.weight * 1000).rounded() / 1000
            guard let candidate = try? SBJResolutionCandidate(path: components, weight: weight,
                unmatchedKeys: match.unmatchedIndices.map { keys[$0] }, resolved: group.key.resolved, complete: groupComplete) else { throw .unavailable }
            candidates.append(candidate)
        }
        let unknown = keys.filter { !recognized.contains(SBJPathMatcher.comparisonKey($0)) }
        return .init(candidates: candidates, unrecognizedKeys: unknown, searchComplete: complete)
    }

    /// Project the real member trie, factoring identical suffixes. A dependent
    /// mapping chooses one member and only its own continuation. Projection
    /// never invents a cross-owner combination.
    private func project(_ shape: ArraySlice<Slot>, members: Members, remaining: inout Int,
                         complete: inout Bool) -> [SBJResolutionComponent]? {
        guard let first = shape.first else { return members.terminal ? [] : nil }
        let rest = shape.dropFirst()
        switch first {
        case .key(let key):
            guard let suffix = project(rest, members: members, remaining: &remaining, complete: &complete) else { return nil }
            return [.key(key)] + suffix
        case .member:
            var branches: [String: [SBJResolutionComponent]] = [:]
            for key in members.children.keys.sorted() {
                guard remaining > 0 else { complete = false; break }
                remaining -= 1
                guard let child = members.children[key], let suffix = project(rest, members: child, remaining: &remaining, complete: &complete) else {
                    complete = false; continue
                }
                branches[key] = suffix
            }
            let keys = branches.keys.sorted()
            guard let firstKey = keys.first, let firstSuffix = branches[firstKey] else { return nil }
            if keys.count == 1 { return [.key(firstKey)] + firstSuffix }
            if branches.values.allSatisfy({ $0 == firstSuffix }) { return [.alternatives(keys)] + firstSuffix }
            // Only a genuinely common suffix may follow the mapping.
            var count = 0
            for component in firstSuffix.reversed() {
                guard branches.values.allSatisfy({ $0.count > count && $0[$0.count - count - 1] == component }) else { break }
                count += 1
            }
            let shared = Array(firstSuffix.suffix(count))
            return [.branches(branches.mapValues { Array($0.dropLast(count)) })] + shared
        }
    }
}
