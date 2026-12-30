import Foundation
import SBJLocalization

/// UI-independent description of a model annotated with `@SBJStructure`.
///
/// SBJStructure declarations describe the model; they do not intercept property
/// access or automatically enforce invariants. Consumers explicitly choose when
/// to inspect metadata, content state, or validation rules.
public protocol SBJStructured: SBJNomenclatureProviding, SBJMethodProviding, SBJInvariantCheckable, SBJSwiftExpressionRepresentable {
	/// Canonical discoverable stored and computed properties, in declaration order.
	static var sbjProperties: [SBJPropertyMetadata<Self>] { get }
	/// Primary declaration's contribution; structural extensions append to it.
	static var _sbjDeclaredProperties: [SBJPropertyMetadata<Self>] { get }
	/// Source-name lookup for nomenclature without constructing property metadata.
	/// Generated separately to prevent recursive metadata initialization.
	static func _sbjDeclaredPropertyName(for keyPath: PartialKeyPath<Self>) -> String?
	/// Whether the public definition accounts for all stored state for source export.
	static var sbjHasCompleteStoredDefinition: Bool { get }

	/// Supplemental documentation and accessibility information for a property.
	///
	/// The default implementation returns `nil`. Applications may implement this
	/// method to provide documentation consumed by editors or any other UI/tool.
	static func propertyNomenclature<Value>(for keyPath: KeyPath<Self, Value>) -> SBJNomenclature?
	static func _nomenclature<Value>(for keyPath: KeyPath<Self, Value>) -> SBJNomenclature?

	/// Returns a sensible default instance when the structured type can be
	/// constructed without application-specific context. `@SBJStructure`
	/// synthesizes this when a zero-argument initialization is provably valid.
	static func sbjDefaultValue() -> Self?

	/// Build a structured value from canonicalized JSON member arguments.
	/// Used by typed collection operations without executable Swift generation.
	static func sbjConstructRuntime(fromJSON data: Data) throws -> Self

	/// Initializer parameter mapping used by Swift source export.
	static var sbjSwiftInitializerParameters: [SBJSwiftInitializerParameter] { get }

	/// Stored properties that can be assigned after default construction.
	static var sbjSwiftWritablePropertyNames: Set<String> { get }

	/// Recursively reports whether any structural property contains empty content.
	/// Consumers may treat application-defined types as atomic traversal leaves.
	func sbjContainsEmptyContent(treatingAsLeaf: (Any.Type) -> Bool) -> Bool

	/// Finds every `SBJReferencedContentID` referenced by this structured value and its structured descendants.
	func sbjReferencedContentOccurrences(path: String) -> [SBJReferencedContentOccurrence]
}

public extension SBJStructured {
	static var _sbjDeclaredProperties: [SBJPropertyMetadata<Self>] { [] }
	static var sbjProperties: [SBJPropertyMetadata<Self>] { _sbjDeclaredProperties }
	static func _sbjDeclaredPropertyName(for keyPath: PartialKeyPath<Self>) -> String? { nil }
	static var sbjHasCompleteStoredDefinition: Bool { false }
	/// Assembles declaration-site metadata with the property's runtime accessibility.
	/// Returns nil when neither source contributes accessibility semantics.
	func accessibilityItem<Value>(for keyPath: KeyPath<Self, Value>) -> AccessibleItem? {
		let info = Self.propertyNomenclature(for: keyPath)
		let values = self[keyPath: keyPath] as? any SBJTextPresentable
		guard info != nil || values != nil else { return nil }
		return AccessibleItem(
			label: info?.accessibilityLabel,
			hint: info?.accessibilityHint,
			value: values?.accessibilityValue
		)
	}

	static func propertyNomenclature<Value>(for keyPath: KeyPath<Self, Value>) -> SBJNomenclature? {
		SBJNomenclatureResolver.resolve(_nomenclature(for: keyPath), for: Value.self)
	}

	static func _nomenclature<Value>(for keyPath: KeyPath<Self, Value>) -> SBJNomenclature? { nil }

	static func sbjDefaultValue() -> Self? { nil }

	static func sbjConstructRuntime(fromJSON data: Data) throws -> Self {
		try SBJRuntimeConstruction.construct(Self.self, fromJSON: data)
	}

	func sbjReferencedContentOccurrences(path: String) -> [SBJReferencedContentOccurrence] {
		Self.sbjProperties.filter { $0.storage == .stored }.flatMap { $0.referencedContentOccurrences(in: self, path: path) }
	}

	func sbjReferencedContentOccurrences() -> [SBJReferencedContentOccurrence] { sbjReferencedContentOccurrences(path: "") }

	/// Returns the unique semantic resource identifiers referenced by this structured value.
	func sbjReferencedContentIDs() -> Set<SBJReferencedContentID> {
		Set(sbjReferencedContentOccurrences(path: "").map(\.id))
	}

	func sbjContainsEmptyContent(treatingAsLeaf: (Any.Type) -> Bool = { _ in false }) -> Bool {
		SBJReferenceTraversal.visit(self, operation: .emptyContent, onCycle: false) {
			guard let checkable = self as? any HasContentCheckable else { return false }
			if !checkable.hasContent { return true }
			if treatingAsLeaf(Self.self) { return false }
			return Self.sbjProperties.filter { !$0.isPresentationExcluded }.contains { property in
				property.containsEmptyContent(in: self, treatingAsLeaf: treatingAsLeaf)
			}
		}
	}

	static var sbjSwiftWritablePropertyNames: Set<String> { [] }

	static var sbjSwiftInitializerParameters: [SBJSwiftInitializerParameter] {
		sbjProperties.filter { $0.storage == .stored }.map {
			.init(propertyName: $0.sourceName, label: $0.sourceName)
		}
	}

	/// Describes initializer parameters using their existing Swift export mapping
	/// and the corresponding structural member nomenclature. This is metadata,
	/// not an alternative constructor or a mechanism for invoking Swift initializers.
	static var sbjInitializerMembers: [SBJInitializerMember] {
		let byName = Dictionary(uniqueKeysWithValues: sbjProperties.filter { $0.storage == .stored }.map { ($0.sourceName, $0) })
		return sbjSwiftInitializerParameters.compactMap { parameter in
			guard let property = byName[parameter.propertyName] else { return nil }
			return SBJInitializerMember(parameter: parameter, primaryName: property.primaryName, aliases: property.aliases)
		}
	}

	func sbjSwiftExpression(using encoder: SBJSwiftEncoder, nested: Bool) -> String {
		if let scalar = self as? any SBJStructuralStringScalar { return scalar.sbjStringScalarExpression }
		return SBJReferenceTraversal.visit(self, operation: .source, onCycle: "/* Cyclic reference cannot be reconstructed as a Swift value expression */") {
			guard Self.sbjHasCompleteStoredDefinition else {
				return encoder.codableReconstructionExpression(for: self)
					?? "/* No complete reconstruction for \(Self.self) */"
			}
			let stored = Self.sbjProperties.filter { $0.storage == .stored }
			let propertiesByName = Dictionary(uniqueKeysWithValues: stored.map {
				($0.sourceName, $0)
			})
			let parameters = Self.sbjSwiftInitializerParameters
			// Source construction must cover every stored property exactly once.
			// An unavailable or incomplete constructor can use Codable instead.
			let covered = parameters.map(\.propertyName)
			guard !parameters.isEmpty,
				  covered.count == propertiesByName.count,
				  Set(covered).count == covered.count,
				  covered.allSatisfy({ propertiesByName[$0] != nil }) else {
				// A default-constructible model can be reconstructed using a
				// self-contained Swift closure, provided its entire stored definition is
				// writable. Do not attempt assignments to `let` properties.
				if Self.sbjDefaultValue() != nil,
				   Set(propertiesByName.keys).isSubset(of: Self.sbjSwiftWritablePropertyNames) {
					let assignments = stored.map { property in
						let value = self[keyPath: property.keyPath]
						return (property.sourceName, encoder.expression(for: value))
					}
					return encoder.mutableStructureExpression(
						typeName: String(describing: Self.self),
						assignments: assignments
					)
				}
				return encoder.codableReconstructionExpression(for: self)
					?? "/* No complete reconstruction for \(Self.self) */"
			}
			let arguments = parameters.map { parameter -> SBJSwiftArgument in
				let metadata = propertiesByName[parameter.propertyName]!
				let value = self[keyPath: metadata.keyPath]
				return encoder.argument(value, parameter: parameter, info: metadata.info)
			}
			return encoder.structuredExpression(
				typeName: String(describing: Self.self),
				nested: nested,
				arguments: arguments
			)
		}
	}

	/// Returns the generated structural metadata for a specific property.
	static func propertyMetadata<Value>(
		for keyPath: KeyPath<Self, Value>
	) -> SBJPropertyMetadata<Self>? {
		sbjProperties.first { $0.keyPath == keyPath }
	}
}

public enum SBJPropertyVisibility: Sendable, Equatable { case publicAccess, packageAccess, internalAccess }

public enum SBJPropertyStorage: Sendable, Equatable { case stored, computed }
public enum SBJPropertyAccess: Sendable, Equatable { case readOnly, readWrite }

/// Assignment capability of the declared Swift key path, after structural access
/// restrictions. A reference-writable key path does not need to replace its owner.
public enum SBJPropertyAssignment: Sendable, Equatable {
	case readOnly
	case valueWritable
	case referenceWritable

	public func canAssign(ownerWritable: Bool) -> Bool {
		switch self {
		case .readOnly: false
		case .valueWritable: ownerWritable
		case .referenceWritable: true
		}
	}
}

public protocol SBJTypedPropertyVisitor<Root>: AnyObject {
	associatedtype Root: SBJStructured
	func visit<Value>(_ keyPath: KeyPath<Root, Value>, metadata: SBJPropertyMetadata<Root>)
}

/// UI-independent metadata describing one discoverable property on `Root`.
///
/// The key path identifies the actual model property. `sourceName` is the Swift
/// declaration name, while `displayName` provides SBJStructure's default human-
/// readable presentation. Consumers are free to ignore either value.
public struct SBJPropertyMetadata<Root: SBJStructured> {
	public let sourceName: String
	public let displayName: String
	/// Annotated or autogenerated primary semantic name; also the default presentation.
	public var primaryName: String { displayName }
	public var aliases: [String] { info?.aliases ?? [] }
	public let keyPath: PartialKeyPath<Root>
	public let kind: SBJPropertyKind
	public let visibility: SBJPropertyVisibility
	public let storage: SBJPropertyStorage
	public let access: SBJPropertyAccess
	public let assignment: SBJPropertyAssignment
	public var valueType: Any.Type { type(of: keyPath).valueType }
	public var isPresentationExcluded: Bool { SBJUsagePolicy.isPresentationExcluded(hints) }
	private let typedVisit: (any SBJTypedPropertyVisitor<Root>, Self) -> Void
	private let makeMutable: (Self) -> SBJMutableProperty<Root>?
	private let validateAtPath: (Root, SBJValidationKeyPath) throws -> Void
	private let validateProposed: (Any, SBJValidationKeyPath) throws -> Void
	public let constraints: [SBJPropertyConstraint]
	public let hints: [SBJPropertyHint]
	public let dictionaryKeyGenerator: SBJDictionaryKeyGenerator?
	public let info: SBJNomenclature?
	private let containsEmptyValue: (Root, (Any.Type) -> Bool) -> Bool
	private let structurallyEqualValue: (Root, Root) -> Bool
	private let referencedContentOccurrencesValue: (Root, String) -> [SBJReferencedContentOccurrence]

	public init<Value>(
		sourceName: String,
		displayName: String,
		keyPath: KeyPath<Root, Value>,
		kind: SBJPropertyKind = .inferred,
		storage: SBJPropertyStorage = .stored,
		visibility: SBJPropertyVisibility = .internalAccess,
		access: SBJPropertyAccess = .readOnly,
		constraints: [SBJPropertyConstraint] = [],
		hints: [SBJPropertyHint] = [],
		dictionaryKeyGenerator: SBJDictionaryKeyGenerator? = nil,
		info: SBJNomenclature? = nil,
		structurallyEqual: @escaping (Value, Value) -> Bool = { lhs, rhs in
			SBJStructuralCompare.equals(lhs, rhs)
		},
		validate: ((Root, SBJValidationKeyPath) throws -> Void)? = nil,
		validateValue: ((Value, SBJValidationKeyPath) throws -> Void)? = nil
	) {
		self.sourceName = sourceName
		self.displayName = SBJNomenclature.resolvedTitle(info, fallback: displayName.isEmpty ? sourceName.uncamelCased : displayName)
		self.keyPath = keyPath
		self.kind = kind
		self.storage = storage
		self.visibility = visibility
		self.access = access
		if access != .readWrite {
			self.assignment = .readOnly
		} else if keyPath is ReferenceWritableKeyPath<Root, Value> {
			self.assignment = .referenceWritable
		} else if keyPath is WritableKeyPath<Root, Value> {
			self.assignment = .valueWritable
		} else {
			self.assignment = .readOnly
		}
		self.typedVisit = { visitor, metadata in visitor.visit(keyPath, metadata: metadata) }
		self.makeMutable = { metadata in
			guard metadata.assignment.canAssign(ownerWritable: true),
				  let writable = keyPath as? WritableKeyPath<Root, Value> else { return nil }
			return SBJMutableProperty(metadata: metadata, keyPath: writable)
		}
		self.validateAtPath = validate ?? { root, path in
			if let validateValue { try validateValue(root[keyPath: keyPath], path) }
			else { try SBJInvariantCheck.validate(root[keyPath: keyPath], at: path.appending(keyPath)) }
		}
		self.validateProposed = { proposed, path in
			guard let value = proposed as? Value else { throw SBJProspectiveTransactionError.invalidValueType }
			if let validateValue { try validateValue(value, path) }
			else {
				guard validate == nil, constraints.isEmpty else { throw SBJProspectiveTransactionError.unsupportedValidation }
				try SBJInvariantCheck.validate(value, at: path.appending(keyPath))
			}
		}
		self.constraints = constraints
		self.hints = hints
		self.dictionaryKeyGenerator = dictionaryKeyGenerator
		self.info = info
		self.containsEmptyValue = { root, treatingAsLeaf in
			SBJContentCheck.containsEmptyContent(
				root[keyPath: keyPath],
				treatingAsLeaf: treatingAsLeaf
			)
		}
		self.structurallyEqualValue = { lhs, rhs in
			structurallyEqual(lhs[keyPath: keyPath], rhs[keyPath: keyPath])
		}
		self.referencedContentOccurrencesValue = { root, path in
			SBJReferencedContentTraversal.occurrences(
				in: root[keyPath: keyPath],
				path: SBJReferencedContentTraversal.appending(sourceName, to: path)
			)
		}
	}

	public func value(in root: Root) -> Any { root[keyPath: keyPath] }
	public func visitTypedProperty(with visitor: any SBJTypedPropertyVisitor<Root>) { typedVisit(visitor, self) }
	public func mutableProperty() -> SBJMutableProperty<Root>? { makeMutable(self) }
	public func validate(in root: Root, at path: SBJValidationKeyPath) throws { try validateAtPath(root, path) }
	/// Validate the proposed property value without reading or assigning the owner.
	public func precheck(_ value: Any, at path: SBJValidationKeyPath = .root) throws {
		try validateProposed(value, path)
	}

	/// Finds resource references in this property and its structured descendants.
	public func referencedContentOccurrences(in root: Root, path: String = "") -> [SBJReferencedContentOccurrence] {
		referencedContentOccurrencesValue(root, path)
	}

	/// Compares this property between two roots using structural-value semantics.
	public func structurallyEquals(in lhs: Root, _ rhs: Root) -> Bool {
		structurallyEqualValue(lhs, rhs)
	}

	/// Validates this property value using its structural key path.
	public func validationError(in root: Root) -> SBJValidationError? {
		do { try validate(in: root, at: .root); return nil }
		catch let error as SBJValidationError { return error }
		catch { return nil }
	}

	/// Shared semantic search for both read-only and writable properties.
	public func matchesSearch(
		in root: Root,
		query: String,
		traversalOptions: SBJTraversalOptions = .all
	) -> Bool {
		traversalOptions.includes(self) && sbjPredicated(label: displayName, value: value(in: root), search: query, traversalOptions: traversalOptions)
	}

	/// User-meaningful content, independent of writability and storage.
	public func hasContent(in root: Root) -> Bool {
		SBJContentCheck.hasContent(value(in: root))
	}

	/// Recursively checks this property's value for empty content.
	public func containsEmptyContent(
		in root: Root,
		treatingAsLeaf: (Any.Type) -> Bool = { _ in false }
	) -> Bool {
		containsEmptyValue(root, treatingAsLeaf)
	}
}

/// The structural type category inferred from the Swift property declaration.
///
/// Property annotations refine rules and hints; they are not required to establish
/// the kind. ``inferred`` is reserved for model types that do not map to a built-in
/// SBJStructure category.
public enum SBJPropertyKind: Sendable, Equatable {
	case inferred
	case text
	case bool
	case integer
	case number
	case optional
	case array
	case set
	case dictionary
	case url
	case uuid
	case date
	case data
	case color
}

/// A business rule declared for a model property.
///
/// These values are descriptive metadata. They do not intercept assignment or
/// enforce themselves. Validation and other consumers explicitly interpret them.
public enum SBJPropertyConstraint: Sendable, Equatable {
	case stringRules(SBJStringRules)
	case integerRules(SBJIntegerRules)
	case numberRules(SBJNumberRules)
	case optionalRules(SBJOptionalRules)
	/// Whether the visual and semantic editors may offer unit changes.
	/// This is an editing policy, not a constraint on arbitrary Swift mutation.
	case unitMutable(Bool)
	/// Preferred unit for creating a new measurement in this field.
	case defaultUnit(SBJDefaultUnit)
	/// Required stored measurement unit, independently of the preferred creation unit.
	case requiredUnit(SBJDefaultUnit)
	case unitSystem(MeasurementSystem)
	/// Minimum numeric magnitude in the measurement’s stored unit.
	case unitMinimum(Double)
	case arrayRules(SBJArrayRules)
	case setRules(SBJSetRules)
	case dictionaryRules(SBJDictionaryRules)
	case dictionaryKeyRule(SBJDictionaryMemberRuleValue)
	case dictionaryValueRule(SBJDictionaryMemberRuleValue)
	case unique
	/// Human-readable representation of the compiler-checked element key path.
	/// Generated validation retains and uses the actual key path expression.
	case uniqueBy(String)
	case dataRules(SBJDataRules)
	case uuidRules(SBJUUIDRules)
	case dateRules(SBJDateRules)
	case durationRules(SBJDurationRules)
	case urlRules(SBJURLRules)
}

/// Non-invariant usage or presentation information declared on a model property.
/// Consumers may honor these hints, but they do not participate in validation.
public enum SBJPropertyHint: Sendable, Equatable {
	case fieldPresentation(SBJFieldPresentationValue)
	/// Presentation of each Array or Set element (second annotation occurrence).
	case elementFieldPresentation(SBJFieldPresentationValue)
	case arrayPresentation(SBJArrayPresentationValue)
	case setPresentation(SBJSetPresentationValue)
	case dictionaryPresentation(SBJDictionaryPresentationValue)
	case stringPresentation(SBJStringPresentationValue)
	case colorPresentation(SBJColorPresentationValue)
	/// Model-declared semantic name accessor for an array/set element or dictionary value.
	case elementName(AnyKeyPath & Sendable)
	/// Semantic name of the immediate optional member, not a nested collection member.
	case optionalElementName(AnyKeyPath & Sendable)
	/// Typed programmatic identity accessor, independent of semantic naming.
	case elementIdentity(AnyKeyPath & Sendable)
}
