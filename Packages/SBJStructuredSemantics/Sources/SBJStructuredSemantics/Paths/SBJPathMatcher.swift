import Foundation

/// Match explicit structural key occurrences only. Case folding is the sole
/// normalization. Coverage is fixed by the multiplicity of each literal key;
/// order is measured by inversions among matched input occurrences.
struct SBJPathMatch: Hashable, Sendable {
    let unmatchedIndices: [Int]
    let matchedCount: Int
    let inversions: Int
    let terminal: Bool

    var weight: Double {
        let total = matchedCount + unmatchedIndices.count
        guard total > 0, matchedCount > 0 else { return 0 }
        let coverage = Double(matchedCount) / Double(total)
        let endpoint = terminal ? 10.0 : 0.0
        guard matchedCount > 1 else { return (70 * coverage + endpoint) / 80 }
        let pairs = matchedCount * (matchedCount - 1) / 2
        let order = 1 - Double(inversions) / Double(pairs)
        return min(1, (70 * coverage + 20 * order + endpoint) / 100)
    }
}

struct SBJPathMatcher {
    private let keys: [String]
    private let counts: [String: Int]

    init(keys: [String]) {
        self.keys = keys.map(Self.comparisonKey)
        counts = Dictionary(grouping: self.keys, by: { $0 }).mapValues(\.count)
    }

    static func comparisonKey(_ key: String) -> String {
        key.folding(options: [.caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Explore the possible one-to-one correspondences for repeated keys.
    /// Equal-key matches can always be assigned monotonically without making
    /// the inversion count worse. Never greedily consume the first occurrence.
    /// A bounded search returns nil rather than reporting an unproven score.
    func match(path: [String], remainingWork: inout Int) -> SBJPathMatch? {
        let folded = path.map(Self.comparisonKey)
        let positions = Dictionary(grouping: folded.indices, by: { folded[$0] })
        var needed = counts.mapValues { $0 }
        for key in needed.keys { needed[key] = min(needed[key] ?? 0, positions[key]?.count ?? 0) }
        let target = needed.values.reduce(0, +)
        guard target > 0 else {
            return .init(unmatchedIndices: Array(keys.indices), matchedCount: 0, inversions: 0, terminal: false)
        }
        var remainingInputs = counts
        var last: [String: Int] = [:]
        var matched: [Int] = []
        var unmatched: [Int] = []
        var best: SBJPathMatch?
        var exhausted = false
        func search(_ index: Int, inversions: Int, terminal: Bool) {
            guard !exhausted else { return }
            guard remainingWork > 0 else { exhausted = true; return }
            remainingWork -= 1
            if index == keys.count {
                guard matched.count == target else { return }
                let candidate = SBJPathMatch(unmatchedIndices: unmatched, matchedCount: target, inversions: inversions, terminal: terminal)
                if let previous = best {
                    if candidate.weight > previous.weight || (candidate.weight == previous.weight &&
                        candidate.unmatchedIndices.lexicographicallyPrecedes(previous.unmatchedIndices)) { best = candidate }
                } else { best = candidate }
                return
            }
            let key = keys[index]
            let availableInputs = remainingInputs[key] ?? 0
            let required = needed[key] ?? 0
            remainingInputs[key] = availableInputs - 1
            defer { remainingInputs[key] = availableInputs }
            if required > 0, let options = positions[key] {
                let prior = last[key]
                for (offset, position) in options.enumerated() where position > (prior ?? -1) && options.count - offset >= required {
                    let added = matched.reduce(0) { $0 + ($1 > position ? 1 : 0) }
                    last[key] = position
                    needed[key] = required - 1
                    matched.append(position)
                    search(index + 1, inversions: inversions + added, terminal: terminal || position == path.count - 1)
                    matched.removeLast()
                    needed[key] = required
                    last[key] = prior
                    if exhausted { return }
                }
            }
            if availableInputs > required {
                unmatched.append(index)
                search(index + 1, inversions: inversions, terminal: terminal)
                unmatched.removeLast()
            }
        }
        search(0, inversions: 0, terminal: false)
        return exhausted ? nil : best
    }
}

