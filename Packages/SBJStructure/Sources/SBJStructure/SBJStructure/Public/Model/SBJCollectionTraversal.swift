import Foundation

/// A model-only description of an element in a collection traversal.
/// The logical identifier and current location are separate: an element with a
/// unique model identifier can move without changing its logical identity.
public struct SBJCollectionTraversalElement<Element> {
    public let value: Element
    public let title: String
    public let identifier: String
    public let location: String
    public let index: Int?

    public init(value: Element, title: String, identifier: String, location: String, index: Int? = nil) {
        self.value = value
        self.title = title
        self.identifier = identifier
        self.location = location
        self.index = index
    }
}

/// Canonical, UI-independent collection traversal order and identity policy.
/// Consumers project these entries into editor rows, diagnostics, or visitors.
public enum SBJCollectionTraversal {
    public static func array<Element>(
        _ values: [Element], itemTitleKey: AnyKeyPath? = nil, itemIdentifierKey: String? = nil,
        identityKeyPath: AnyKeyPath? = nil
    ) -> [SBJCollectionTraversalElement<Element>] {
        let identifiers = values.map { element in
            if let identityKeyPath {
                return SBJCollectionItemIdentification.stableIdentifier(for: element, identityKeyPath: identityKeyPath)
            }
            return SBJCollectionItemIdentification.stableIdentifier(for: element, itemIdentifierKey: itemIdentifierKey)
        }
        var counts: [String: Int] = [:]
        for identifier in identifiers.compactMap({ $0 }) { counts[identifier, default: 0] += 1 }
        return values.enumerated().map { index, element in
            let unique = identifiers[index].flatMap { counts[$0] == 1 ? $0 : nil }
            return .init(
                value: element,
                title: SBJCollectionItemIdentification.arrayTitle(for: element, index: index, itemTitleKey: itemTitleKey),
                identifier: "item:\(unique ?? "slot:\(index)")",
                location: "index:\(index)", index: index
            )
        }
    }

    /// Resolve the current position of a previously enumerated array element.
    ///
    /// Unique model identities are re-resolved after reorder or insertion. An
    /// element without a unique configured identity remains positional, matching
    /// the editor's established behavior. Callers performing deferred writes
    /// should separately reject positional references when their snapshots
    /// are stale.
    public static func currentIndex<Element>(
        of item: SBJCollectionTraversalElement<Element>,
        in values: [Element],
        itemIdentifierKey: String? = nil, identityKeyPath: AnyKeyPath? = nil
    ) -> Int? {
        guard let originalIndex = item.index else { return nil }
        if let identityKeyPath, item.identifier != "item:slot:\(originalIndex)" {
            let matches = values.indices.filter { index in
                guard let token = SBJCollectionItemIdentification.stableIdentifier(for: values[index], identityKeyPath: identityKeyPath) else { return false }
                return item.identifier == "item:\(token)"
            }
            return matches.count == 1 ? matches.first : nil
        }
        if item.identifier != "item:slot:\(originalIndex)",
           let itemIdentifierKey,
           let identifier = SBJCollectionItemIdentification.stableIdentifier(
               for: item.value, itemIdentifierKey: itemIdentifierKey
           ) {
            return SBJCollectionItemIdentification.uniqueIndex(
                in: values, identifier: identifier, itemIdentifierKey: itemIdentifierKey
            )
        }
        return values.indices.contains(originalIndex) ? originalIndex : nil
    }

    /// Whether a reference depends on array position rather than model identity.
    public static func isPositional<Element>(
        _ item: SBJCollectionTraversalElement<Element>
    ) -> Bool {
        guard let index = item.index else { return false }
        return item.identifier == "item:slot:\(index)"
    }

    public static func set<Element: Hashable>(
        _ values: Set<Element>, itemTitleKey: AnyKeyPath? = nil
    ) -> [SBJCollectionTraversalElement<Element>] {
        SBJCollectionOrdering.sorted(values).map { element in
            let token = "item:\(String(reflecting: type(of: element))):\(String(reflecting: element))"
            return .init(value: element,
                         title: SBJCollectionItemIdentification.title(for: element, itemTitleKey: itemTitleKey),
                         identifier: token, location: token)
        }
    }

    public static func dictionary<Key: Hashable, Value>(
        _ values: [Key: Value], itemTitleKey: AnyKeyPath? = nil
    ) -> [SBJCollectionTraversalElement<(key: Key, value: Value)>] {
        SBJCollectionOrdering.sortedEntries(values).map { key, value in
            let token = "key:\(String(reflecting: key))"
            return .init(value: (key: key, value: value), title: SBJCollectionItemIdentification.dictionarySemanticKey(for: value, key: key, elementName: itemTitleKey),
                         identifier: token, location: token)
        }
    }
}
