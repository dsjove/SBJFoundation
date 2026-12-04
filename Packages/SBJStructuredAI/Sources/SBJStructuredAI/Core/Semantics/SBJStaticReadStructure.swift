import Foundation
import SBJLocalization
import SBJStructure

/// The model-facing definition is derived solely from declared types. Paths
/// describe declarations, not instance addresses or collection cardinalities.
struct SBJStaticReadStructure: Sendable {
    enum Kind: Sendable { case leaf, structure, array, set, dictionary }
	enum Step: Equatable, Sendable {
		case field(String), member, enumPayload([String], String), memberName
	}

	struct Declaration: Sendable {
		let title: String
		let path: [Step]
		let type: String
		let description: String
		let info: SBJNomenclature?
		let cases: [String]
		let kind: Kind

		var metadata: SBJSemanticValue {
			var fields: [String: SBJSemanticValue] = [
				"title": .text(title),
				"type": .text(type), "description": .text(description.isEmpty ? title : description),
				"nomenclature": .object([
					"title": .text(info?.nonEmptyTitle ?? title),
					"summary": info?.summary.map(SBJSemanticValue.text) ?? .null,
					"details": info?.details.map(SBJSemanticValue.text) ?? .null,
					"aliases": .array((info?.aliases ?? []).map(SBJSemanticValue.text))
				])
			]
			if !cases.isEmpty { fields["cases"] = .array(cases.map(SBJSemanticValue.text)) }
			return .object(fields)
		}
	}

    let declarations: [Declaration]
    let schemaRoot: SBJKeyPathSchema.Node?

    init(type: Any.Type, traversalOptions: SBJTraversalOptions) throws {
        var builder = Builder(traversalOptions: traversalOptions)
        let info = (type as? any SBJNomenclatureProviding.Type)?.nomenclature
        schemaRoot = try builder.node(type: type, title: info?.nonEmptyTitle ?? String(describing: type),
                                   path: [], info: info, description: SBJSemanticDescription.type(type), ancestors: [])
        declarations = builder.declarations
    }

	private struct Builder {
        let traversalOptions: SBJTraversalOptions
		var declarations: [Declaration] = []

		static func aliases(_ title: String, _ info: SBJNomenclature?) -> [String] {
			func folded(_ text: String) -> String {
				text.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
			}
			var seen = Set([folded(title)])
			let aliases = (info?.aliases ?? []).filter { !$0.isEmpty && seen.insert(folded($0)).inserted }
			return aliases
		}

		mutating func node(type declared: Any.Type, title: String, path: [Step], info supplied: SBJNomenclature?,
						   description: String, ancestors: Set<ObjectIdentifier>,
						   constraints: [SBJPropertyConstraint] = [], collectionMember: Bool = false, hints: [SBJPropertyHint] = [], configuredMemberName: Bool = false) throws -> SBJKeyPathSchema.Node? {
			var type = declared
			var optionalCount = 0
			while case .optional(let wrapped)? = SBJStructuralType.container(of: type) {
				optionalCount += 1
				type = wrapped
			}
			let optional = optionalCount > 0
			let info = supplied ?? (type as? any SBJNomenclatureProviding.Type)?.nomenclature
			let identity = ObjectIdentifier(type)
			guard !ancestors.contains(identity), ancestors.count < 128 else {
				throw SBJSemanticReadError.graphTooDeep(title)
			}
			var next = ancestors
			next.insert(identity)
			let container = SBJStructuralType.container(of: type)
			let kind: Kind
			switch container {
			case .array?: kind = .array
			case .set?: kind = .set
			case .dictionary?: kind = .dictionary
			default: kind = !SBJStructuralType.isAtomic(type) && (type is any SBJStructured.Type || type is any SBJStructuredEnum.Type) ? .structure : .leaf
			}
			let enumeration = type as? any SBJEnumCaseIdentifiable.Type
			declarations.append(.init(title: title, path: path, type: String(describing: declared),
									  description: description, info: info, cases: enumeration?.sbjCaseNames ?? [],
									  kind: kind))
			let projection = SBJConstraintProjection(constraints)
			var children: [SBJKeyPathSchema.Node] = []
            var bodyTypeName = String(describing: type)
            var tags = String(repeating: "o", count: optionalCount)
			switch container {
			case .array(let element)?, .set(let element)?:
				tags += kind == .array ? "a" : "s"
				if let child = try node(type: element, title: "Element", path: path + [.member], info: nil,
										description: SBJSemanticDescription.join([SBJSemanticDescription.type(element), SBJSemanticDescription.rules(projection.collectionElement.constraints)]),
										ancestors: next, constraints: projection.collectionElement.constraints, collectionMember: true, configuredMemberName: SBJStructuralCollectionKeys.title(in: hints) != nil) {
					// Fold all wrappers into the field tag. Preserve the original
                    // element declaration path for the typed resolver.
                    tags += child.tags
                    children = child.children
                    bodyTypeName = child.bodyTypeName ?? String(describing: element)
				}
			case .dictionary(let key, let value)?:
                tags += "d"
				let entryPath = path + [.member]
				_ = try node(type: key, title: "Key", path: entryPath + [.field("key")], info: nil,
									   description: SBJSemanticDescription.join([SBJSemanticDescription.type(key), SBJSemanticDescription.rules(projection.dictionaryKey.constraints)]), ancestors: next, constraints: projection.dictionaryKey.constraints)
				let valueNode = try node(type: value, title: "Value", path: entryPath + [.field("value")], info: nil,
										 description: SBJSemanticDescription.join([SBJSemanticDescription.type(value), SBJSemanticDescription.rules(projection.dictionaryValue.constraints)]), ancestors: next, constraints: projection.dictionaryValue.constraints, collectionMember: true, configuredMemberName: SBJStructuralCollectionKeys.title(in: hints) != nil)
				// Preserve explicit entry key/value paths in the typed API;
                // the collection tag describes the dictionary value directly.
                if let valueNode {
                    tags += valueNode.tags
                    children = valueNode.children
                    bodyTypeName = valueNode.bodyTypeName ?? String(describing: value)
                }
			default:
				if SBJStructuralType.isAtomic(type) {
					break
				} else if let associated = type as? any SBJStructuredEnum.Type {
					children = try enumChildren(associated, path: path, ancestors: next)
				} else if let structure = type as? any SBJStructured.Type {
					children = try properties(structure, path: path, ancestors: next)
				}
			}
			if collectionMember, configuredMemberName, kind == .structure, !SBJCollectionItemIdentification.hasDeclaredName(type) {
				declarations.append(.init(title: "name", path: path + [.memberName], type: "String?", description: SBJSemanticMessages.memberNameDescription, info: nil, cases: [], kind: .leaf))
				children.append(.init(title: "name", tags: "o", children: []))
			}
			// Empty structures are omitted, but optional presence and collection
			// counts remain addressable even when their element type is opaque.
			if kind == .structure, children.isEmpty, !optional, enumeration == nil, !collectionMember {
				declarations.removeLast()
				return nil
			}
            return .init(title: title, aliases: Self.aliases(title, info),
                         tags: tags, children: children, bodyTypeName: bodyTypeName)

		}

		mutating func properties<Root: SBJStructured>(_ type: Root.Type, path: [Step], ancestors: Set<ObjectIdentifier>) throws -> [SBJKeyPathSchema.Node] {
			var result: [SBJKeyPathSchema.Node] = []
			for declaration in SBJStructuralTraversal.definition(of: type, options: traversalOptions) {
				let property = declaration.metadata
				if let child = try node(type: declaration.valueType, title: declaration.displayName,
										path: path + [.field(declaration.sourceName)], info: declaration.info,
										description: SBJSemanticDescription.property(property), ancestors: ancestors,
										constraints: declaration.constraints, hints: property.hints) { result.append(child) }
			}
			return result
		}

		private struct PayloadKey: Hashable {
			let name: String
			let type: ObjectIdentifier
		}

		mutating func enumChildren<Root: SBJStructuredEnum>(_ type: Root.Type, path: [Step], ancestors: Set<ObjectIdentifier>) throws -> [SBJKeyPathSchema.Node] {
			// Merge same-named, same-typed payloads. Case membership is retained
			// in the read path; a declaration never selects an inactive payload.
			var groups: [(name: String, type: Any.Type, cases: [String])] = []
			var indices: [PayloadKey: Int] = [:]
			for name in type.sbjCaseNames {
				for value in type.sbjAssociatedCases.first(where: { $0.sourceName == name })?.associatedValues ?? [] {
					let key = PayloadKey(name: value.name, type: ObjectIdentifier(value.valueType))
					if let index = indices[key] {
						groups[index].cases.append(name)
					} else {
						indices[key] = groups.count
						groups.append((value.name, value.valueType, [name]))
					}
				}
			}
			var result: [SBJKeyPathSchema.Node] = []
			for group in groups {
				let ambiguous = groups.filter { $0.name == group.name }.count > 1
				let title = ambiguous ? group.name + " " + group.cases.joined(separator: "/") : group.name
				if let child = try node(type: group.type, title: title,
										path: path + [.enumPayload(group.cases, group.name)], info: nil,
										description: SBJSemanticDescription.join([SBJSemanticDescription.type(group.type), SBJSemanticMessages.casesDescription(group.cases)]),
										ancestors: ancestors) { result.append(child) }
			}
			return result
		}
	}
}
