import Foundation

/// Supplies a type's default human-facing meaning independently of structural metadata.
/// Property-specific nomenclature can override each attribute independently.
public protocol SBJNomenclatureProviding {
    static var nomenclature: SBJNomenclature { get }
}

public extension SBJNomenclatureProviding {
    /// An annotated type need not repeat its name in a nomenclature declaration.
    /// Resolve this descriptor against the type to obtain the generated semantic type.
    static var nomenclature: SBJNomenclature { .init() }
}

extension Optional: SBJNomenclatureProviding where Wrapped: SBJNomenclatureProviding {
    public static var nomenclature: SBJNomenclature {
        SBJNomenclatureResolver.resolve(nil, for: Wrapped.self) ?? Wrapped.nomenclature
    }
}

public extension SBJNomenclature {
    /// Fills absent attributes from the defaults without mutating either value.
    /// Children are merged by exact stable key, recursively for shared keys.
    func mergingDefaults(from defaults: SBJNomenclature) -> SBJNomenclature {
        SBJNomenclature(
            title: nonEmptyTitle ?? defaults.title,
            semanticType: semanticType ?? defaults.semanticType,
            summary: summary ?? defaults.summary,
            details: details ?? defaults.details,
            aliases: aliases.isEmpty ? defaults.aliases : aliases,
            symbol: symbol ?? defaults.symbol,
            accessibilityLabel: accessibilityLabel ?? defaults.accessibilityLabel,
            accessibilityHint: accessibilityHint ?? defaults.accessibilityHint,
            children: children.merging(defaults.children) { specific, fallback in
                specific.mergingDefaults(from: fallback)
            }
        )
    }
}

/// Ownership wrappers contribute no domain type of their own. A many-valued
/// property inherits the element's meaning but retains its own title and
/// accessibility label; neither is a member's title or accessible name.
private protocol SBJNomenclatureOwnership {
    static var ownedType: Any.Type { get }
    static var isMany: Bool { get }
}

extension Optional: SBJNomenclatureOwnership {
    fileprivate static var ownedType: Any.Type { Wrapped.self }
    fileprivate static var isMany: Bool { false }
}
extension Array: SBJNomenclatureOwnership {
    fileprivate static var ownedType: Any.Type { Element.self }
    fileprivate static var isMany: Bool { true }
}
extension Set: SBJNomenclatureOwnership {
    fileprivate static var ownedType: Any.Type { Element.self }
    fileprivate static var isMany: Bool { true }
}
extension Dictionary: SBJNomenclatureOwnership {
    fileprivate static var ownedType: Any.Type { Value.self }
    fileprivate static var isMany: Bool { true }
}

/// Resolves property-specific terminology against type defaults, including a
/// generated human-readable domain type for nomenclature-providing types.
/// Unannotated types (including primitives) do not acquire invented meaning.
/// No instance is constructed or inspected.
public enum SBJNomenclatureResolver {
    public static func resolve(
        _ propertyNomenclature: SBJNomenclature?, for type: Any.Type
    ) -> SBJNomenclature? {
        guard let defaults = typeDefaults(for: type) else { return propertyNomenclature }
        return propertyNomenclature?.mergingDefaults(from: defaults) ?? defaults
    }

    private static func typeDefaults(for type: Any.Type) -> SBJNomenclature? {
        if let ownership = type as? any SBJNomenclatureOwnership.Type {
            guard let owned = typeDefaults(for: ownership.ownedType) else { return nil }
            guard ownership.isMany else { return owned }
            return .init(semanticType: owned.semanticType, summary: owned.summary,
                         details: owned.details, aliases: owned.aliases,
                         symbol: owned.symbol, children: owned.children)
        }
        guard let provider = type as? any SBJNomenclatureProviding.Type else { return nil }
        let declared = provider.nomenclature
        guard declared.semanticType == nil else { return declared }
        // Generic arguments describe implementation, not the domain kind. An
        // explicit semanticType is the single source for specialized meanings.
        let spelling = String(describing: type)
        let nominalName = spelling.prefix { $0 != "<" }
        let fallback = String(nominalName).uncamelCased
        return declared.mergingDefaults(from: .init(semanticType: fallback.isEmpty ? nil : fallback))
    }
}
