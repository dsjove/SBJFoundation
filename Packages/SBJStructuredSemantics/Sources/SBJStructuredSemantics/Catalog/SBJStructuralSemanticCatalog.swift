import SBJStructure
import Foundation
import SBJLocalization

/// Canonical declaration steps, independent of live collection identity.
public typealias SBJDeclarationPath = [SBJStructuralSemanticStep]

/// Declaration addresses, not live instance addresses. Collection keys never
/// occupy a declaration path; enum payloads retain their owning case.
public enum SBJStructuralSemanticStep: Hashable, Sendable {
	case property(String)
	case member
	case optionalMember
	case dictionaryKey
	case dictionaryValue
	case enumPayload(caseName: String, name: String)
}

public enum SBJStructuralSemanticKind: Sendable, Equatable {
	case leaf, structure, enumeration, optional, array, set, dictionary
}

public struct SBJStructuralSemanticCase: Sendable {
	public let sourceName: String
	public let nomenclature: SBJNomenclature?
	public let hasChildren: Bool
	public var primaryName: String {
		SBJNomenclature.resolvedTitle(nomenclature, fallback: sourceName.uncamelCased)
	}

	public init(sourceName: String, nomenclature: SBJNomenclature?, hasChildren: Bool = false) {
		self.sourceName = sourceName
		self.nomenclature = nomenclature
		self.hasChildren = hasChildren
	}
}

public typealias SBJSemanticPropertyOverlay = SBJStructuralOverlayMetadata

public struct SBJStructuralSemanticDeclaration: Sendable {
	public let valueCapabilities: SBJStructuralValueCapabilities
	public var hasValue: Bool { valueCapabilities.hasValue }
	public var hasChildren: Bool {
		valueCapabilities.hasChildren || kind == .enumeration ||
			(kind == .optional && !isAtomic && !(unwrappedType is any SBJStructuralStringScalar.Type) && unwrappedType is any SBJEnumCaseIdentifiable.Type)
	}
	public var isAtomic: Bool { valueCapabilities.isAtomic }
	public var propertyOverlay: SBJSemanticPropertyOverlay? { valueCapabilities.propertyOverlay }
	/// Logical value type, not a replacement type for an owner without a value.
	public var logicalValueType: Any.Type? { valueCapabilities.valueType }
	/// Existing assignment type; full structural replacement remains distinct.
	public var projectedValueType: Any.Type { logicalValueType ?? declaredType }
	/// Literal grammar belongs to the actual value type, including an overlay's destination.
	public var valueFormat: String? {
		guard var type = logicalValueType else { return nil }
		while case .optional(let wrapped)? = SBJStructuralType.container(of: type) { type = wrapped }
		return (type as? any SBJStructuralStringScalar.Type)?.stringFormat
	}
	public var projectedConstraints: [SBJPropertyConstraint] { propertyOverlay?.constraints ?? constraints }
	public var supportsProjectedAssignment: Bool {
		!path.contains(.dictionaryKey) &&
			(propertyOverlay?.writeAssignment.canAssign(ownerWritable: isWritable) ?? isWritable)
	}

	public let path: [SBJStructuralSemanticStep]
	public let title: String
	public var primaryName: String { title }
	public var aliases: [String] { nomenclature?.aliases ?? [] }
	public var sourceName: String? { if case .property(let name)? = path.last { return name }; return nil }
	public let nomenclature: SBJNomenclature?
	public let declaredType: Any.Type
	public let unwrappedType: Any.Type
	public let optionalDepth: Int
	public let kind: SBJStructuralSemanticKind
	public let propertyKind: SBJPropertyKind?
	public let storage: SBJPropertyStorage?
	public let visibility: SBJPropertyVisibility?
	public let access: SBJPropertyAccess
	/// Structural permission only; runtime presence and validation still apply.
	public let isWritable: Bool
	public let constraints: [SBJPropertyConstraint]
	public let hints: [SBJPropertyHint]
	public let cases: [SBJStructuralSemanticCase]
	public let localVocabulary: [String]
	public let typeName: String
	public let vocabulary: [String]
	/// True when further expansion was stopped by a cycle or depth limit.
	public let truncated: Bool
}

/// Instance-independent, presentation-neutral vocabulary with structural context.
/// Does not construct values or enumerate runtime collection members.
public struct SBJStructuralSemanticCatalog: Sendable {
	public let declarations: [SBJStructuralSemanticDeclaration]
	/// Methods attached to declaration owners, not additional value paths.
	public let methods: [SBJStructuralSemanticMethod]
	public let rootType: Any.Type
	public let options: SBJTraversalOptions
	public let branch: [SBJStructuralSemanticStep]
	/// True when the requested branch was not reached because traversal stopped.
	public let branchTruncated: Bool

	public init(type: Any.Type, options: SBJTraversalOptions = .all, maximumDepth: Int = 64, branch: [SBJStructuralSemanticStep] = []) {
		self.rootType = type
		self.options = options
		self.branch = branch
		var builder = Builder(options: options, maximumDepth: max(0, maximumDepth), branch: branch)
		let info = SBJNomenclatureResolver.resolve(nil, for: type)
		builder.build(type, title: SBJStructuralType.primaryName(of: type), info: info)
		declarations = builder.declarations
		methods = SBJStructuralSemanticMethod.collect(from: builder.declarations, options: options)
		branchTruncated = builder.branchTruncated
	}

	public func declaration(at path: [SBJStructuralSemanticStep]) -> SBJStructuralSemanticDeclaration? {
		if let exact = declarations.first(where: { $0.path == path }) { return exact }
		let matches = declarations.filter { Self.explicitSteps(in: $0.path, requested: path) != nil }
		return matches.min { $0.path.count < $1.path.count }
	}

	/// Match a requested path while allowing optional layers to be omitted.
	/// Returned indices distinguish explicitly selected optional members.
	static func explicitSteps(in canonical: [SBJStructuralSemanticStep], requested: [SBJStructuralSemanticStep]) -> Set<Int>? {
		var index = 0
		var explicit = Set<Int>()
		for (offset, step) in canonical.enumerated() {
			if index < requested.count, step == requested[index] {
				explicit.insert(offset)
				index += 1
			} else if step != .optionalMember { return nil }
		}
		return index == requested.count ? explicit : nil
	}

	public func descendants(of path: [SBJStructuralSemanticStep]) -> [SBJStructuralSemanticDeclaration] {
		declarations.filter { $0.path.count > path.count && $0.path.starts(with: path) }
	}

	/// A scoring strategy can use lexical matching, embeddings or application rules.
	/// Nonfinite scores are discarded; ties preserve declaration order.
	public func ranked(limit: Int, score: (SBJStructuralSemanticDeclaration) throws -> Double) rethrows -> [(declaration: SBJStructuralSemanticDeclaration, score: Double)] {
		guard limit > 0 else { return [] }
		let scored = try declarations.enumerated().compactMap { index, declaration -> (Int, SBJStructuralSemanticDeclaration, Double)? in
			let value = try score(declaration)
			return value.isFinite ? (index, declaration, value) : nil
		}
		return scored.sorted { $0.2 == $1.2 ? $0.0 < $1.0 : $0.2 > $1.2 }
			.prefix(limit).map { ($0.1, $0.2) }
	}

	private struct Attributes: Sendable {
		let constraints: [SBJPropertyConstraint]
		let hints: [SBJPropertyHint]
		let propertyKind: SBJPropertyKind?
		let storage: SBJPropertyStorage?
		let visibility: SBJPropertyVisibility?
		let access: SBJPropertyAccess
		let writable: Bool

		static let root = Self(constraints: [], hints: [], propertyKind: nil, storage: nil,
							   visibility: nil, access: .readWrite, writable: true)

		func member(constraints: [SBJPropertyConstraint], writable: Bool, collectionElement: Bool = false) -> Self {
			let memberHints: [SBJPropertyHint] = collectionElement ? hints.compactMap { hint in
				if case .elementFieldPresentation(let presentation) = hint { return .fieldPresentation(presentation) }; return nil
			} : []
			return .init(constraints: constraints, hints: memberHints, propertyKind: nil, storage: nil,
				  visibility: nil, access: writable ? .readWrite : .readOnly, writable: self.writable && writable)
		}
	}

	private struct Builder {
		let options: SBJTraversalOptions
		let maximumDepth: Int
		let branch: [SBJStructuralSemanticStep]
		var declarations: [SBJStructuralSemanticDeclaration] = []
		var branchTruncated = false

		/// Declaration context for one occurrence, not a global visited-type set.
		private struct Work {
			let declared: Any.Type
			let path: [SBJStructuralSemanticStep]
			let title: String
			let info: SBJNomenclature?
			let inherited: [String]
			let ancestors: Set<ObjectIdentifier>
			let attributes: Attributes
		}

		mutating func build(_ type: Any.Type, title: String, info: SBJNomenclature?) {
			let root = Work(declared: type, path: [], title: title, info: info,
							inherited: [], ancestors: [], attributes: .root)
			// Declaration order is canonical ownership-first. The existing
			// depth and per-branch cycle policy bounds declaration expansion;
			// no new global occurrence limit is introduced here.
			_ = SBJStructuralTraversal.traverse(from: root, order: .ownershipFirst, maximumNodes: .max) { work in
				visit(work)
			}
		}

		private mutating func visit(_ work: Work) -> SBJTraversalStep<Work> {
			let (declared, path, title, info) = (work.declared, work.path, work.title, work.info)
			let (inherited, ancestors, attributes) = (work.inherited, work.ancestors, work.attributes)
			let comparisonPath = branch.contains(.optionalMember) ? path : path.filter { $0 != .optionalMember }
			guard comparisonPath.starts(with: branch) || branch.starts(with: comparisonPath) else { return .children([], complete: true) }
			let type = declared
			var unwrapped = declared
			var optionalDepth = 0
			while case .optional(let wrapped)? = SBJStructuralType.container(of: unwrapped) { unwrapped = wrapped; optionalDepth += 1 }
			let metadata = SBJNomenclatureResolver.resolve(info, for: type)
			let identity = ObjectIdentifier(type)
			let capabilities = SBJStructuralType.valueCapabilities(of: type,
				atomicOverride: SBJStructuralType.atomicityOverride(in: attributes.hints), options: options)
			let kind: SBJStructuralSemanticKind
			if optionalDepth > 0 { kind = .optional }
			else {
				switch SBJStructuralType.container(of: type) {
				case .optional?: kind = .optional
				case .array?: kind = .array
				case .set?: kind = .set
				case .dictionary?: kind = .dictionary
				default:
					if type is any SBJStructuralStringScalar.Type { kind = .leaf }
					else if type is any SBJStructuredEnum.Type || (type is any SBJEnumCaseIdentifiable.Type && !capabilities.isAtomic) { kind = .enumeration }
					else if type is any SBJStructured.Type { kind = .structure }
					else { kind = .leaf }
				}
			}
			let enumeration = kind == .leaf && type is any SBJStructuralStringScalar.Type
				? nil : type as? any SBJEnumCaseIdentifiable.Type
			let payloadCases = (type as? any SBJStructuredEnum.Type).map { casesWithPayloads($0) } ?? []
			let cases = enumeration?.sbjCaseNames.map { name in
				SBJStructuralSemanticCase(sourceName: name, nomenclature: enumeration?.sbjCaseNomenclature(for: name),
					hasChildren: payloadCases.contains(name))
			} ?? []
			let expandable = kind == .optional || capabilities.hasChildren
			let truncated = expandable && (ancestors.contains(identity) || path.count >= maximumDepth)
			var local = [title]
			if case .property(let name)? = path.last { local.append(name) }
			if let metadata {
				local += [metadata.title, metadata.summary ?? "", metadata.details ?? ""] + metadata.aliases
			}
			local = unique(local)
			let vocabulary = unique(inherited + local)
			if comparisonPath.starts(with: branch) {
				declarations.append(.init(valueCapabilities: capabilities, path: path, title: title, nomenclature: metadata,
					declaredType: declared, unwrappedType: unwrapped, optionalDepth: optionalDepth, kind: kind,
					propertyKind: attributes.propertyKind, storage: attributes.storage, visibility: attributes.visibility,
					access: attributes.access, isWritable: attributes.writable, constraints: attributes.constraints,
					hints: attributes.hints, cases: cases, localVocabulary: local,
					typeName: String(describing: declared), vocabulary: vocabulary, truncated: truncated))
			}
			if truncated && !comparisonPath.starts(with: branch) { branchTruncated = true }
			guard !truncated else { return .children([], complete: false) }
			let projection = SBJConstraintProjection(attributes.constraints)
			var next = ancestors
			next.insert(identity)
			switch SBJStructuralType.container(of: type) {
			case .optional(let wrapped)?:
				let innerHints = attributes.hints.filter { if case .optionalElementName = $0 { return false }; return true }
				let innerConstraints = attributes.constraints.filter { if case .optionalRules = $0 { return false }; return true }
				return .children([.init(declared: wrapped, path: path + [.optionalMember], title: title,
					info: metadata, inherited: vocabulary, ancestors: next,
					attributes: .init(constraints: innerConstraints, hints: innerHints, propertyKind: nil,
						storage: nil, visibility: nil, access: attributes.access, writable: attributes.writable))], complete: true)
			case .array(let element)?, .set(let element)?:
				return .children([.init(declared: element, path: path + [.member], title: "Element", info: nil,
					inherited: vocabulary, ancestors: next,
					attributes: attributes.member(constraints: projection.collectionElement.constraints, writable: true, collectionElement: true))], complete: true)
			case .dictionary(let key, let value)?:
				return .children([
					.init(declared: key, path: path + [.member, .dictionaryKey], title: "Key", info: nil,
						inherited: vocabulary, ancestors: next,
						attributes: attributes.member(constraints: projection.dictionaryKey.constraints, writable: false)),
					.init(declared: value, path: path + [.member, .dictionaryValue], title: "Value", info: nil,
						inherited: vocabulary, ancestors: next,
						attributes: attributes.member(constraints: projection.dictionaryValue.constraints, writable: true, collectionElement: true))
				], complete: true)
			default:
				if type is any SBJStructuralStringScalar.Type { return .children([], complete: true) }
				if let enumeration = type as? any SBJStructuredEnum.Type {
					return .children(payloadChildren(enumeration, path: path, vocabulary: vocabulary, ancestors: next, attributes: attributes), complete: true)
				} else if let structure = type as? any SBJStructured.Type {
					return .children(propertyChildren(structure, path: path, vocabulary: vocabulary, ancestors: next, attributes: attributes), complete: true)
				}
				return .children([], complete: true)
			}
		}

		private func casesWithPayloads<Enum: SBJStructuredEnum>(_ type: Enum.Type) -> Set<String> {
			Set(type.sbjAssociatedCases.filter { !$0.associatedValues.isEmpty }.map(\.sourceName))
		}

		func unique(_ terms: [String]) -> [String] {
			var seen = Set<String>()
			return terms.filter { !$0.isEmpty && seen.insert($0).inserted }
		}

		private func propertyChildren<Root: SBJStructured>(
			_ type: Root.Type,
			path: [SBJStructuralSemanticStep],
			vocabulary: [String],
			ancestors: Set<ObjectIdentifier>,
			attributes: Attributes
		) -> [Work] {
			SBJStructuralTraversal.definition(of: type, options: options).map { property in
				.init(declared: property.valueType, path: path + [.property(property.sourceName)], title: property.primaryName,
					info: property.info, inherited: vocabulary, ancestors: ancestors,
					attributes: .init(constraints: property.constraints, hints: property.hints,
						propertyKind: property.kind, storage: property.metadata.storage,
						visibility: property.metadata.visibility, access: property.metadata.access,
						writable: !path.contains(.dictionaryKey) && type is any SBJMutableStructure.Type &&
							property.metadata.assignment.canAssign(ownerWritable: attributes.writable)))
			}
		}

		private func payloadChildren<Root: SBJStructuredEnum>(
			_ type: Root.Type,
			path: [SBJStructuralSemanticStep],
			vocabulary: [String],
			ancestors: Set<ObjectIdentifier>,
			attributes: Attributes
		) -> [Work] {
			type.sbjAssociatedCases.flatMap { item in
				let info = type.sbjCaseNomenclature(for: item.sourceName)
				let terms = vocabulary + [item.sourceName, info?.title ?? "", info?.summary ?? "", info?.details ?? ""] + (info?.aliases ?? [])
				return item.associatedValues.map { value in
					Work(declared: value.valueType, path: path + [.enumPayload(caseName: item.sourceName, name: value.name)], title: value.primaryName,
						info: value.nomenclature, inherited: terms, ancestors: ancestors, attributes: attributes.member(constraints: [], writable: true))
				}
			}
		}
	}
}
