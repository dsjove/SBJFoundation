import Foundation
import SBJLocalization

/// UI-independent helpers for deriving stable, human-readable identities for
/// collection elements.
///
/// `itemTitleKey` is the compiler-checked key path recorded by the structural
/// `.elementName` metadata hint. Consumers such as editors, diagnostics, loggers,
/// and exporters can use the same naming rules without depending on SwiftUI.
public enum SBJCollectionItemIdentification {
    /// Returns the configured item title when available, otherwise a readable
    /// declared name or readable description of the element itself.
    public static func title<Element>(for element: Element, itemTitleKey: AnyKeyPath? = nil) -> String {
        configuredTitle(for: element, itemTitleKey: itemTitleKey)
            ?? declaredName(for: element)
            ?? displayTitle(element)
            ?? String(describing: element)
    }

    /// Semantic key of a dictionary member. No implicit Name-property lookup.
    public static func dictionarySemanticKey<Value, Key>(for value: Value, key: Key, elementName: AnyKeyPath?) -> String {
        configuredTitle(for: value, itemTitleKey: elementName) ?? String(describing: key)
    }

    /// Returns a title derived specifically from the configured `.elementName`
    /// property, or `nil` when no key is configured or that property has no
    /// usable value.
    public static func configuredTitle<Element>(
        for element: Element,
        itemTitleKey: AnyKeyPath?
    ) -> String? {
        guard let itemTitleKey,
              let raw = element[keyPath: itemTitleKey],
              let title = displayTitle(raw),
              !title.isEmpty else {
            return nil
        }
        return title
    }

    /// Returns an array element title suitable for a structural path. Arrays
    /// have an intrinsic position, so the index is used when no configured title,
    /// declared name or presentation value can be derived.
    public static func arrayTitle<Element>(
        for element: Element,
        index: Int,
        itemTitleKey: AnyKeyPath? = nil
    ) -> String {
        configuredTitle(for: element, itemTitleKey: itemTitleKey)
            ?? declaredName(for: element)
            ?? ((element as? any SBJTextPresentable)?.presentedValue).flatMap { $0.isEmpty ? nil : $0 }
            ?? "[\(index)]"
    }

    /// Whether a real discoverable Name property exists, even when its value is empty.
    public static func hasDeclaredName(_ type: Any.Type) -> Bool {
        guard let structured = type as? any SBJStructured.Type else { return false }
        return structured.sbjHasDeclaredName
    }

    private static func nameProperty<Root: SBJStructured>(in type: Root.Type) -> SBJPropertyMetadata<Root>? {
        type.sbjProperties.filter { !$0.isPresentationExcluded }.first { $0.sourceName == "name" }
    }

    /// The declared Name value, independent of any generated collection label.
    public static func declaredName(for value: Any) -> String? {
        guard let structured = value as? any SBJStructured else { return nil }
        return declaredName(in: structured)
    }

    private static func declaredName<Root: SBJStructured>(in value: Root) -> String? {
        guard let property = nameProperty(in: Root.self),
              let title = displayTitle(value[keyPath: property.keyPath]),
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return title
    }

    /// Stable string token for a configured collection item identifier property.
    /// The key is normally supplied by `@SBJArray(uniqueBy:)`.
    public static func stableIdentifier<Element>(
        for element: Element,
        itemIdentifierKey: String?
    ) -> String? {
        guard let itemIdentifierKey,
              let raw = propertyValue(named: itemIdentifierKey, in: element) else { return nil }
        return "\(String(reflecting: type(of: raw))):\(String(reflecting: raw))"
    }

    /// Typed identity uses the complete compiler-checked accessor.
    public static func stableIdentifier<Element>(for element: Element, identityKeyPath: AnyKeyPath) -> String? {
        guard let raw = element[keyPath: identityKeyPath] else { return nil }
        return "\(String(reflecting: type(of: raw))):\(String(reflecting: raw))"
    }

    /// Locate exactly one item with this configured identifier. If an identifier
    /// is missing or duplicated, there is no safe target for an editor binding.
    /// Returning nil is intentional: never redirect an edit to the first match.
    public static func uniqueIndex<Element>(
        in elements: [Element],
        identifier: String,
        itemIdentifierKey: String
    ) -> Int? {
        var match: Int?
        for (index, element) in elements.enumerated() {
            guard stableIdentifier(for: element, itemIdentifierKey: itemIdentifierKey) == identifier else { continue }
            guard match == nil else { return nil }
            match = index
        }
        return match
    }

    private static func propertyValue(named key: String, in value: Any) -> Any? {
        if let structured = value as? any SBJStructured {
            return structuredProperty(named: key, in: structured)
        }
        // Compatibility with uniqueBy key paths on unannotated third-party items.
        var mirror: Mirror? = Mirror(reflecting: value)
        while let current = mirror {
            for child in current.children where child.label == key {
                return child.value
            }
            mirror = current.superclassMirror
        }
        return nil
    }

    private static func structuredProperty<Root: SBJStructured>(named key: String, in value: Root) -> Any? {
        Root.sbjProperties.first { $0.sourceName == key }?.value(in: value)
    }

    private static func displayTitle(_ value: Any) -> String? {
        if case .optional? = SBJStructuralType.container(of: type(of: value)),
           let container = value as? any SBJStructuralValueContainer {
            guard let child = container.sbjStructuralChildren(itemTitleKey: nil, itemIdentifierKey: nil).first else { return nil }
            return displayTitle(child.value)
        }
        if let string = value as? String { return string }
        return String(describing: value).uncamelCased
    }
}

private extension SBJStructured {
    static var sbjHasDeclaredName: Bool {
        sbjProperties.filter { !$0.isPresentationExcluded }.contains { $0.sourceName == "name" }
    }
}

/// Deterministic ordering for otherwise unordered collections.
///
/// This is intended for stable traversal and output (diagnostics, logging,
/// snapshots, editors, etc.), not as a replacement for a model's semantic
/// ordering. Natural scalar values are compared by value; other values use
/// their structural display title with a reflected-description tie breaker.
public enum SBJCollectionOrdering {
    public static func sorted<Element: Hashable>(_ values: Set<Element>) -> [Element] {
        values.sorted { lhs, rhs in
            compare(lhs, rhs)
        }
    }

    public static func sortedEntries<Key: Hashable, Value>(
        _ values: [Key: Value]
    ) -> [(key: Key, value: Value)] {
        values.sorted { lhs, rhs in
            compare(lhs.key, rhs.key)
        }
    }

    private static func compare<T>(_ lhs: T, _ rhs: T) -> Bool {
        switch (lhs, rhs) {
        case let (lhs as String, rhs as String): return lhs.localizedStandardCompare(rhs) == .orderedAscending
        case let (lhs as Int, rhs as Int): return lhs < rhs
        case let (lhs as Int8, rhs as Int8): return lhs < rhs
        case let (lhs as Int16, rhs as Int16): return lhs < rhs
        case let (lhs as Int32, rhs as Int32): return lhs < rhs
        case let (lhs as Int64, rhs as Int64): return lhs < rhs
        case let (lhs as UInt, rhs as UInt): return lhs < rhs
        case let (lhs as UInt8, rhs as UInt8): return lhs < rhs
        case let (lhs as UInt16, rhs as UInt16): return lhs < rhs
        case let (lhs as UInt32, rhs as UInt32): return lhs < rhs
        case let (lhs as UInt64, rhs as UInt64): return lhs < rhs
        case let (lhs as Double, rhs as Double): return lhs < rhs
        case let (lhs as Float, rhs as Float): return lhs < rhs
        default:
            let left = SBJCollectionItemIdentification.title(for: lhs)
            let right = SBJCollectionItemIdentification.title(for: rhs)
            let result = left.localizedStandardCompare(right)
            if result != .orderedSame { return result == .orderedAscending }
            return String(reflecting: lhs) < String(reflecting: rhs)
        }
    }
}
