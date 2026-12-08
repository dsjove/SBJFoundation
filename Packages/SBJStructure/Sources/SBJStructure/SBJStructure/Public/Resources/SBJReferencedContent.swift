import Foundation
import SBJLocalization

/// Stable identity of separately stored content referenced from an SBJStructured model.
/// This is a model-level identifier, not a URL, bundled resource lookup, or a document identifier.
///
/// The identifier is deliberately string-backed so hand-authored Swift documents
/// can use readable, stable resource names while generated/user resources may use UUID strings.
public struct SBJReferencedContentID: RawRepresentable, Codable, Hashable, Sendable, Comparable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// One occurrence of a referenced-content identifier in an SBJStructured value graph.
public struct SBJReferencedContentOccurrence: Sendable, Equatable, Hashable {
    public let id: SBJReferencedContentID
    public let path: String

    public init(id: SBJReferencedContentID, path: String) {
        self.id = id
        self.path = path
    }
}

/// Traversal of referenced-content identifiers used by persistence, diagnostics and tools.
///
/// Traversal enters only generated `SBJStructured` properties and standard value
/// containers (optional/collection/set/dictionary/tuple/associated enum payloads).
/// Arbitrary non-structured objects are treated as leaves.
public enum SBJReferencedContentTraversal {
    public static func occurrences<Value>(in value: Value, path: String = "") -> [SBJReferencedContentOccurrence] {
        collect(value, path: path)
    }

    private static func collect(_ value: Any, path: String) -> [SBJReferencedContentOccurrence] {
        if let id = value as? SBJReferencedContentID {
            return [.init(id: id, path: path)]
        }
        if let structured = value as? any SBJStructured {
            return structured.sbjReferencedContentOccurrences(path: path)
        }

        if let associated = value as? any SBJStructuredEnum {
            return collectAssociated(associated, path: path)
        }
        if value is any SBJEnumCaseIdentifiable { return [] }
        if let container = value as? any SBJStructuralValueContainer {
            let children = container.sbjStructuralChildren(itemTitleKey: nil, itemIdentifierKey: nil)
            if case .optional? = SBJStructuralType.container(of: type(of: value)) {
                return children.flatMap { collect($0.value, path: path) }
            }
            return children.enumerated().flatMap { index, child in
                if let key = child.dictionaryKey {
                    return collect(key, path: appending("[\(index)].key", to: path))
                        + collect(child.value, path: appending("[\(index)].value", to: path))
                }
                return collect(child.value, path: appending("[\(index)]", to: path, separator: ""))
            }
        }
        // Compatibility for unannotated tuple and enum payloads.
        let mirror = Mirror(reflecting: value)
        switch mirror.displayStyle {
        case .optional:
            guard let child = mirror.children.first else { return [] }
            return collect(child.value, path: path)
        case .collection, .set:
            return mirror.children.enumerated().flatMap { index, child in
                collect(child.value, path: appending("[\(index)]", to: path, separator: ""))
            }
        case .dictionary:
            return mirror.children.enumerated().flatMap { index, child -> [SBJReferencedContentOccurrence] in
                let pair = Array(Mirror(reflecting: child.value).children)
                guard pair.count == 2 else { return [] }
                return collect(pair[0].value, path: appending("[\(index)].key", to: path))
                    + collect(pair[1].value, path: appending("[\(index)].value", to: path))
            }
        case .tuple:
            return mirror.children.enumerated().flatMap { index, child in
                let component = child.label ?? "[\(index)]"
                return collect(child.value, path: appending(component, to: path, separator: component.hasPrefix("[") ? "" : "."))
            }
        case .enum:
            // Unannotated enums have no generated payload accessors.
            return mirror.children.flatMap { child in
                collect(child.value, path: appending(child.label ?? "value", to: path))
            }
        default:
            return []
        }
    }

    private static func collectAssociated<Root: SBJStructuredEnum>(_ value: Root, path: String) -> [SBJReferencedContentOccurrence] {
        guard let active = Root.sbjAssociatedCases.first(where: { $0.matches(value) }) else { return [] }
        let base = appending(active.sourceName, to: path)
        return zip(active.associatedValues, value.sbjActiveAssociatedChildren()).enumerated().flatMap { index, pair in
            let component = pair.0.constructorLabel ?? (active.associatedValues.count == 1 ? nil : ".\(index)")
            return collect(pair.1.value, path: component.map { appending($0, to: base) } ?? base)
        }
    }

    public static func appending(_ component: String, to path: String, separator: String = ".") -> String {
        guard !path.isEmpty else { return component }
        return path + separator + component
    }
}

extension SBJReferencedContentID: SBJStructuralComparable {
    public func sbjStructuralEquals(_ other: Self) -> Bool { rawValue.sbjStructuralEquals(other.rawValue) }
}
