import SBJLocalization

/// Type-level inspection of standard Swift containers without constructing a value.
/// Child types are ordered as wrapped value, element, or dictionary key then value.
public enum SBJStructuralType {
	/// The declared type's presentation name; type identity remains the metatype.
	public static func primaryName(of type: Any.Type) -> String {
		let info = SBJNomenclatureResolver.resolve(nil, for: type)
		let name = String(describing: type)
		return SBJNomenclature.resolvedTitle(info, fallback: name.uncamelCased)
	}

	public enum Container {
		case optional(Any.Type)
		case array(Any.Type)
		case set(Any.Type)
		case dictionary(key: Any.Type, value: Any.Type)

		public var childTypes: [Any.Type] {
			switch self {
			case .optional(let type), .array(let type), .set(let type): [type]
			case .dictionary(let key, let value): [key, value]
			}
		}
	}

	public static func container(of type: Any.Type) -> Container? {
		(type as? any SBJStructuralContainerType.Type)?.sbjContainer
	}
}

private protocol SBJStructuralContainerType {
	static var sbjContainer: SBJStructuralType.Container { get }
}

extension Optional: SBJStructuralContainerType {
	fileprivate static var sbjContainer: SBJStructuralType.Container { .optional(Wrapped.self) }
}
extension Array: SBJStructuralContainerType {
	fileprivate static var sbjContainer: SBJStructuralType.Container { .array(Element.self) }
}
extension Set: SBJStructuralContainerType {
	fileprivate static var sbjContainer: SBJStructuralType.Container { .set(Element.self) }
}
extension Dictionary: SBJStructuralContainerType {
	fileprivate static var sbjContainer: SBJStructuralType.Container { .dictionary(key: Key.self, value: Value.self) }
}

/// Runtime presence, separate from content and structural validity.
public enum SBJOptionalPresence: Equatable {
	case notOptional, notSet, set

	public var count: Int? {
		switch self {
		case .notOptional: nil
		case .notSet: 0
		case .set: 1
		}
	}
}

private protocol SBJOptionalPresenceProviding {
	var sbjOptionalPresence: SBJOptionalPresence { get }
}

extension Optional: SBJOptionalPresenceProviding {
	fileprivate var sbjOptionalPresence: SBJOptionalPresence {
		switch self {
		case .none: .notSet
		case .some: .set
		}
	}
}

private protocol SBJStructuralCountProviding { var sbjCollectionCount: Int { get } }
extension Optional: SBJStructuralCountProviding {
	fileprivate var sbjCollectionCount: Int { sbjOptionalPresence.count ?? 0 }
}
extension Array: SBJStructuralCountProviding { fileprivate var sbjCollectionCount: Int { count } }
extension Set: SBJStructuralCountProviding { fileprivate var sbjCollectionCount: Int { count } }
extension Dictionary: SBJStructuralCountProviding { fileprivate var sbjCollectionCount: Int { count } }

public extension SBJStructuralType {
	static func collectionCount(of value: Any) -> Int? {
		let type = Swift.type(of: value)
		guard container(of: type) != nil,
			  let collection = value as? any SBJStructuralCountProviding else { return nil }
		return collection.sbjCollectionCount
	}

	static func optionalPresence(of value: Any) -> SBJOptionalPresence {
		guard case .optional? = container(of: Swift.type(of: value)) else { return .notOptional }
		return (value as? any SBJOptionalPresenceProviding)?.sbjOptionalPresence ?? .notOptional
	}
}


/// Instance-independent value access and declared child capability.
/// Neither a missing observation nor an empty collection changes these facts.
/// Child capability describes the selected discovery options, not enumeration
/// completeness. Optional wrappers are transparent for child capability.
public struct SBJStructuralValueCapabilities: Sendable {
	public let isAtomic: Bool
	public let valueType: Any.Type?
	public let hasChildren: Bool
	public let propertyOverlay: SBJStructuralOverlayMetadata?
	public var hasValue: Bool { valueType != nil }
}

/// Type-erased declaration metadata, not an access or authorization decision.
/// Retain each designated property's meaning independently of the owner's name.
public struct SBJStructuralOverlayMetadata: Sendable {
	public let valueType: Any.Type
	public let readSource: String?
	public let writeSource: String?
	public let readNomenclature: SBJNomenclature?
	public let writeNomenclature: SBJNomenclature?
	public let constraints: [SBJPropertyConstraint]
	public let writeAssignment: SBJPropertyAssignment
	public var isWritable: Bool { writeAssignment.canAssign(ownerWritable: true) }

	fileprivate init<Root: SBJStructuralPropertyOverlay>(_ type: Root.Type) {
		let overlay = type.propertyOverlay
		valueType = overlay.valueType
		readSource = overlay.readMetadata?.sourceName
		writeSource = overlay.writeMetadata?.sourceName
		writeAssignment = overlay.writeMetadata?.assignment ?? .readOnly
		readNomenclature = overlay.readMetadata?.info
		writeNomenclature = overlay.writeMetadata?.info
		constraints = overlay.writeMetadata?.constraints ?? []
	}
}

public extension SBJStructuralType {
	/// Logical value access and child capability are independent. A compound
	/// non-atomic owner without an overlay has no direct domain value. Its
	/// full structural representation remains available. Opaque leaves and
	/// enumerations can expose a value; conversion support is a separate fact.
	static func valueCapabilities(
		of type: Any.Type,
		atomicOverride: Bool? = nil,
		options: SBJTraversalOptions = .all
	) -> SBJStructuralValueCapabilities {
		var unwrapped = type
		while case .optional(let wrapped)? = container(of: unwrapped) { unwrapped = wrapped }
		let atomic = isAtomic(type, override: atomicOverride)
		let stringScalar = unwrapped is any SBJStructuralStringScalar.Type
		let overlay = (unwrapped as? any SBJStructuralPropertyOverlay.Type).map { SBJStructuralOverlayMetadata($0) }
		let leaf = container(of: unwrapped) == nil &&
			(!(unwrapped is any SBJStructured.Type) && !(unwrapped is any SBJStructuredEnum.Type))
		let hasValue = atomic || overlay != nil || leaf || stringScalar
		return .init(isAtomic: atomic, valueType: overlay?.valueType ?? (hasValue ? type : nil),
			hasChildren: !stringScalar && !SBJStructuralTraversal.childTypes(of: unwrapped, options: options).isEmpty,
			propertyOverlay: overlay)
	}
}
