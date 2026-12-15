import SBJLocalization

/// Source-level case identity of an enum, independently of its raw values or
/// localized display text. Generated for every enum annotated @SBJStructure.
public protocol SBJEnumCaseIdentifiable: SBJNomenclatureProviding, SBJMethodProviding {
    static var sbjCaseNames: [String] { get }
    var sbjCaseName: String { get }
    static func sbjCaseNomenclature(for caseName: String) -> SBJNomenclature?
}

public extension SBJEnumCaseIdentifiable {
    static func sbjCaseNomenclature(for caseName: String) -> SBJNomenclature? { nil }

    /// The same resolved static case name used by structural catalogs and presentations.
    static func sbjCasePrimaryName(for caseName: String) -> String {
        SBJNomenclature.resolvedTitle(sbjCaseNomenclature(for: caseName), fallback: caseName.uncamelCased)
    }

    var sbjCasePrimaryName: String { Self.sbjCasePrimaryName(for: sbjCaseName) }

    static func sbjCaseName(for value: Any) -> String? {
        (value as? Self)?.sbjCaseName
    }
}

/// Marker for an annotated enum with one or more associated-value payloads.
/// Payload-aware consumers should use this rather than treating all enums with
/// case-name metadata as recursive structures.
public protocol SBJStructuredEnum: SBJEnumCaseIdentifiable, SBJDefaultValueCreatable, SBJStructuralComparable, SBJStructuralMutationNode, HasContentCheckable {
    static var sbjAssociatedCases: [SBJAssociatedCase<Self>] { get }
}

/// A presentation-neutral, type-preserving consumer of an enum payload.
public protocol SBJTypedAssociatedValueVisitor<Root>: AnyObject {
    associatedtype Root
    func visit<Value>(
        name: String,
        get: @escaping (Root) -> Value,
        set: @escaping (inout Root, Value) -> Void
    )
}

/// One payload of an associated-value enum. The typed accessor is retained by
/// a generic closure, so no `Any` casts or SwiftUI dependencies are required.
public struct SBJAssociatedValue<Root> {
    public let name: String
    public let valueType: Any.Type
    public let constructorLabel: String?
    public var nomenclature: SBJNomenclature? {
        SBJNomenclatureResolver.resolve(nil, for: valueType)
    }
    public var primaryName: String {
        SBJNomenclature.resolvedTitle(nomenclature, fallback: name.uncamelCased)
    }
    private let dispatch: (any SBJTypedAssociatedValueVisitor<Root>) -> Void

    public init<Value>(
        name: String,
        constructorLabel: String? = nil,
        get: @escaping (Root) -> Value,
        set: @escaping (inout Root, Value) -> Void
    ) {
        self.name = name
        self.constructorLabel = constructorLabel
        self.valueType = Value.self
        self.dispatch = { $0.visit(name: name, get: get, set: set) }
    }

    public func visit(_ visitor: any SBJTypedAssociatedValueVisitor<Root>) {
        dispatch(visitor)
    }
}

/// Case matching, optional creation, and payload access, independent of UI.
public struct SBJAssociatedCase<Root> {
    public let sourceName: String
    public let associatedValues: [SBJAssociatedValue<Root>]
    private let matchesValue: (Root) -> Bool
    private let createValue: () -> Root?

    public init(
        sourceName: String,
        matches: @escaping (Root) -> Bool,
        makeDefault: @escaping () -> Root?,
        associatedValues: [SBJAssociatedValue<Root>]
    ) {
        self.sourceName = sourceName
        self.matchesValue = matches
        self.createValue = makeDefault
        self.associatedValues = associatedValues
    }

    public func matches(_ value: Root) -> Bool { matchesValue(value) }
    public func makeDefaultValue() -> Root? { createValue() }
}


public extension SBJStructuredEnum {
    var hasContent: Bool {
        let children = sbjActiveAssociatedChildren()
        return children.isEmpty || children.contains { SBJContentCheck.hasContent($0.value) }
    }

    func invariant(at keyPath: SBJValidationKeyPath) throws {
        for (ordinal, child) in sbjActiveAssociatedChildren().enumerated() {
            try SBJInvariantCheck.validate(child.value, at: keyPath.appending(associatedCase: sbjCaseName, ordinal: ordinal, title: child.title))
        }
    }
}
