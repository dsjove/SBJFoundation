import SBJLocalization

/// Adds a directly accessible logical value to a structured owner.
/// The designated read and write properties express access roles, not
/// necessarily constituents of a compound value. The owner and all of its
/// discoverable properties retain their structural identity.
/// Overlay conformance neither implies nor requires semantic atomicity.
public protocol SBJStructuralPropertyOverlay: SBJStructured {
    static var propertyOverlay: SBJPropertyOverlay<Self> { get }
}

public enum SBJPropertyOverlayRead {
    case unavailable
    case value(Any)
}

/// An overlay describes access, not storage or atomicity. Its logical value
/// type is independent of the owner's type. The designated properties retain
/// their own nomenclature, constraints and structural metadata.
/// The read and write operands share a value type; optional feedback expresses
/// availability, not write optionality.
public struct SBJPropertyOverlay<Root: SBJStructured> {
    public let readKeyPath: PartialKeyPath<Root>
    public let writeKeyPath: PartialKeyPath<Root>?
    public let valueType: Any.Type
    private let readValue: (Root) -> SBJPropertyOverlayRead

    public init<Value>(read: KeyPath<Root, Value?>, write: WritableKeyPath<Root, Value>? = nil) {
        readKeyPath = read
        writeKeyPath = write
        valueType = Value.self
        readValue = { root in
            guard let value = root[keyPath: read] else { return .unavailable }
            return .value(value)
        }
    }

    /// Use this initializer when the read representation is always available.
    public init<Value>(value: KeyPath<Root, Value>, write: WritableKeyPath<Root, Value>? = nil) {
        readKeyPath = value
        writeKeyPath = write
        valueType = Value.self
        readValue = { .value($0[keyPath: value] as Any) }
    }

    public var readMetadata: SBJPropertyMetadata<Root>? {
        Root.sbjProperties.first { $0.keyPath == readKeyPath }
    }

    public var writeMetadata: SBJPropertyMetadata<Root>? {
        guard let writeKeyPath else { return nil }
        return Root.sbjProperties.first { $0.keyPath == writeKeyPath && $0.assignment.canAssign(ownerWritable: true) }
    }

    public func read(in root: Root) throws -> SBJPropertyOverlayRead {
        guard readMetadata != nil else { throw SBJProspectiveTransactionError.unavailableProperty }
        return readValue(root)
    }

    public func precheck(_ value: Any, at path: SBJValidationKeyPath = .root) throws {
        guard let metadata = writeMetadata else { throw SBJProspectiveTransactionError.unavailableProperty }
        try metadata.precheck(value, at: path)
    }
}

public extension SBJPropertyOverlay where Root: SBJProspectiveInvariantCheckable {
    /// Bind the existing prospective transaction to the actual overlay owner.
    /// Its serialization, revision and authorization requirements are unchanged.
    func transaction<Value: Sendable>(
        owner: Root, valueType: Value.Type,
        revision: @escaping () -> SBJStructuralDocumentRevision?,
        authorize: @escaping (SBJProspectiveProposal<Root, Value>) -> SBJStructuralMutationAuthorization = { _ in .review }
    ) throws -> SBJProspectiveTransaction<Root, Value> {
        guard writeMetadata != nil,
              let property = writeKeyPath as? ReferenceWritableKeyPath<Root, Value> else {
            throw SBJProspectiveTransactionError.unavailableProperty
        }
        return .init(owner: owner, property: property, revision: revision, authorize: authorize)
    }
}

public extension SBJStructuralPropertyOverlay {
    /// Existential-friendly read for consumers of heterogeneous structural values.
    func readOverlay() throws -> SBJPropertyOverlayRead {
        try Self.propertyOverlay.read(in: self)
    }
}
