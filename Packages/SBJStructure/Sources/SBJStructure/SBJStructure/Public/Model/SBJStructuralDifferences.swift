import SBJLocalization

/// A difference in the discoverable value projection, not an instruction to
/// write a property. Read-only and computed consequences may appear here.
public struct SBJStructuralDifference {
    public enum Kind: Equatable, Sendable { case added, removed, changed, indeterminate }
    public let kind: Kind
    public let before: SBJStructuralValueOccurrence?
    public let after: SBJStructuralValueOccurrence?
    public var identityPath: [String] { (after ?? before)?.identityPath ?? [] }
}

/// Compares detached, stable structural projections using typed equivalence.
/// Collection shape/order changes are reported at the container; unchanged
/// shapes are compared through their descendants. Opaque unsupported values
/// are conservatively marked indeterminate, never compared using descriptions.
/// Excluded/undiscoverable state is not an audit trail of the entire document.
public enum SBJStructuralDifferences {
    public static func between<Root: SBJStructured>(_ before: Root, _ after: Root,
                                                   options: SBJTraversalOptions) -> [SBJStructuralDifference] {
        if SBJStructuralType.isAtomic(Root.self) { return compare([rootOccurrence(before)], [rootOccurrence(after)]) }
        let left = SBJStructuralTraversal.descendants(in: before, options: options)
        let right = SBJStructuralTraversal.descendants(in: after, options: options)
        return compare(left, right)
    }

    public static func between<Root: SBJStructuredEnum>(_ before: Root, _ after: Root,
                                                       options: SBJTraversalOptions) -> [SBJStructuralDifference] {
        compare([rootOccurrence(before)] + SBJStructuralTraversal.descendants(in: before, options: options),
                [rootOccurrence(after)] + SBJStructuralTraversal.descendants(in: after, options: options))
    }

    private static func rootOccurrence<Root>(_ value: Root) -> SBJStructuralValueOccurrence {
        .init(identityPath: [], locationPath: [], displayPath: [], value: value,
              valueType: Root.self, info: nil, isWritableProperty: false, isPositional: false)
    }

    private static func compare(_ left: [SBJStructuralValueOccurrence],
                                _ right: [SBJStructuralValueOccurrence]) -> [SBJStructuralDifference] {
        // Index the immediate visible children, including associated enum
        // payloads whose case component has no occurrence of its own.
        struct Projection {
            let values: [[String]: [SBJStructuralValueOccurrence]]
            let children: [[String]: [[String]]]

            init(_ occurrences: [SBJStructuralValueOccurrence]) {
                values = Dictionary(grouping: occurrences, by: \.identityPath)
                var children: [[String]: [[String]]] = [:]
                var seen = Set<[String]>()
                for entry in occurrences where !entry.identityPath.isEmpty && seen.insert(entry.identityPath).inserted {
                    var parent = Array(entry.identityPath.dropLast())
                    while !parent.isEmpty && values[parent] == nil { parent.removeLast() }
                    children[parent, default: []].append(entry.identityPath)
                }
                self.children = children
            }
        }
        let old = Projection(left), new = Projection(right)
        var result: [SBJStructuralDifference] = []
        func walk(_ path: [String]) {
            let a = old.values[path] ?? [], b = new.values[path] ?? []
            let lhs = a.first, rhs = b.first
            let kind: SBJStructuralDifference.Kind
            if a.count > 1 || b.count > 1 { kind = .indeterminate }
            else if lhs == nil { kind = .added }
            else if rhs == nil { kind = .removed }
            else if let lhs, let rhs {
                let l = lhs.value, r = rhs.value
                // A dictionary identity token is a locator, not proof of typed
                // key equality. Never discard a changed/unsupported actual key.
                if let lk = lhs.dictionaryKey, let rk = rhs.dictionaryKey,
                   !SBJStructuralCompare.equals(lk, rk) {
                    let keyKind: SBJStructuralDifference.Kind = lk is any SBJStructuralComparable && rk is any SBJStructuralComparable ? .changed : .indeterminate
                    result.append(.init(kind: keyKind, before: lhs, after: rhs))
                    return
                }
                let lc = old.children[path] ?? [], rc = new.children[path] ?? []
                let sameShape = lc == rc
                    && SBJStructuralType.optionalPresence(of: l) == SBJStructuralType.optionalPresence(of: r)
                // Keep array ordering and collection membership changes at the
                // container. Otherwise report each actual visible consequence.
                if sameShape && !lc.isEmpty {
                    for child in lc { walk(child) }
                    return
                }
                if SBJStructuralCompare.equals(l, r) { return }
                kind = l is any SBJStructuralComparable && r is any SBJStructuralComparable ? .changed : .indeterminate
            } else { return }
            result.append(.init(kind: kind, before: lhs, after: rhs))
        }
        if old.values[[]] != nil || new.values[[]] != nil {
            walk([])
        } else {
            var visited = Set<[String]>()
            for path in (old.children[[]] ?? []) + (new.children[[]] ?? []) where visited.insert(path).inserted {
                walk(path)
            }
        }
        return result
    }
}

public struct SBJStructuralMutationResult<Root> {
    public let candidate: Root
    public let differences: [SBJStructuralDifference]
}

public extension SBJStructuralMutation {
    /// Apply a resolved replacement to a detached candidate, validate it, then
    /// report actual visible consequences. The host owns persistence and revision
    /// checks. All getters, setters, isolation and validation must be effect-free.
    /// Replacement values must not alias mutable live state during setter execution.
    static func replacingIsolated<Root: SBJStructured>(
        _ current: Root, at location: ArraySlice<String>, with replacement: Any,
        isolation: SBJStructuralIsolation<Root>, options: SBJTraversalOptions
    ) throws -> SBJStructuralMutationResult<Root> {
        try staging(current, isolation: isolation, options: options) { detached in
            try replacing(detached, at: location, with: replacement)
        }
    }

    /// Common staging boundary for local typed value and collection operations.
    /// The transformation may modify only its supplied detached value; it must
    /// not capture live mutable references, persist changes or dispatch commands.
    static func staging<Root: SBJStructured>(
        _ current: Root, isolation: SBJStructuralIsolation<Root>, options: SBJTraversalOptions,
        transform: (Root) throws -> Root
    ) throws -> SBJStructuralMutationResult<Root> {
        let before = try isolation.snapshot(of: current)
        let detached = try isolation.snapshot(of: current)
        let updated = try transform(detached)
        let candidate = try isolation.snapshot(of: updated)
        try candidate.invariant(at: .root)
        return .init(candidate: candidate, differences: SBJStructuralDifferences.between(before, candidate, options: options))
    }
}
