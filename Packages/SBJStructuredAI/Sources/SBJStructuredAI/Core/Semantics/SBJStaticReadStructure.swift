import Foundation
import SBJLocalization
import SBJStructure

/// The model-facing definition is derived solely from declared types. Paths
/// describe declarations, not instance addresses or collection cardinalities.
struct SBJStaticReadStructure: Sendable {
    enum Kind: Sendable { case leaf, structure, array, set, dictionary }
	enum Step: Hashable, Sendable {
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
        /// The original declaration, before model-facing path projection.
        let semanticDeclaration: SBJStructuralSemanticDeclaration?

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

    let catalog: SBJStructuralSemanticCatalog

    init(type: Any.Type, traversalOptions: SBJTraversalOptions) throws {
        let catalog = SBJStructuralSemanticCatalog(type: type, options: traversalOptions, maximumDepth: 128)
        self.catalog = catalog
        var builder = try Builder(catalog: catalog)
        guard let root = builder.byPath[[]] else { throw SBJSemanticReadError.noDocument }
        schemaRoot = try builder.node(root, title: root.title, path: [], description: SBJSemanticDescription.type(type), collectionMember: false, configuredMemberName: false)
        declarations = builder.declarations
    }

    /// Compatibility projection of the authoritative declaration catalog. The
    /// model wire format folds optional wrappers and dictionary value layers.
    private struct Builder {
        let byPath: [[SBJStructuralSemanticStep]: SBJStructuralSemanticDeclaration]
        let children: [[SBJStructuralSemanticStep]: [SBJStructuralSemanticDeclaration]]
        var declarations: [Declaration] = []

        init(catalog: SBJStructuralSemanticCatalog) throws {
            var index: [[SBJStructuralSemanticStep]: SBJStructuralSemanticDeclaration] = [:]
            for declaration in catalog.declarations {
                guard index.updateValue(declaration, forKey: declaration.path) == nil else {
                    throw SBJSemanticReadError.duplicatePath(String(describing: declaration.path))
                }
            }
            byPath = index
            children = Dictionary(grouping: catalog.declarations.filter { !$0.path.isEmpty }, by: { Array($0.path.dropLast()) })
        }

        static func aliases(_ title: String, _ info: SBJNomenclature?) -> [String] {
            func folded(_ text: String) -> String {
                text.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            }
            var seen = Set([folded(title)])
            return (info?.aliases ?? []).filter { !$0.isEmpty && seen.insert(folded($0)).inserted }
        }

        mutating func node(_ declaration: SBJStructuralSemanticDeclaration, title: String, path: [Step], description: String,
                           collectionMember: Bool, configuredMemberName: Bool) throws -> SBJKeyPathSchema.Node? {
            var body = declaration
            var tags = ""
            while body.kind == .optional {
                guard !body.truncated, let wrapped = byPath[body.path + [.optionalMember]] else {
                    throw SBJSemanticReadError.graphTooDeep(title)
                }
                tags += "o"
                body = wrapped
            }
            guard !body.truncated else { throw SBJSemanticReadError.graphTooDeep(title) }
            let optional = !tags.isEmpty
            let info = declaration.nomenclature ?? body.nomenclature
            let kind: Kind
            switch body.kind {
            case .array: kind = .array
            case .set: kind = .set
            case .dictionary: kind = .dictionary
            case .structure: kind = .structure
            case .enumeration: kind = body.declaredType is any SBJStructuredEnum.Type && !body.isAtomic ? .structure : .leaf
            default: kind = .leaf
            }
            declarations.append(.init(title: title, path: path, type: declaration.typeName,
                                      description: description, info: info, cases: body.cases.map(\.sourceName), kind: kind, semanticDeclaration: declaration))
            var nodes: [SBJKeyPathSchema.Node] = []
            var bodyTypeName = body.typeName
            let named = SBJStructuralCollectionKeys.title(in: body.hints) != nil
            switch kind {
            case .array, .set:
                tags += kind == .array ? "a" : "s"
                if let element = byPath[body.path + [.member]], let child = try node(element, title: "Element", path: path + [.member],
                    description: memberDescription(element), collectionMember: true, configuredMemberName: named) {
                    tags += child.tags; nodes = child.children; bodyTypeName = child.bodyTypeName ?? element.typeName
                }
            case .dictionary:
                tags += "d"
                let entry = body.path + [.member]
                if let key = byPath[entry + [.dictionaryKey]] {
                    _ = try node(key, title: "Key", path: path + [.member, .field("key")], description: memberDescription(key), collectionMember: false, configuredMemberName: false)
                }
                if let value = byPath[entry + [.dictionaryValue]], let child = try node(value, title: "Value", path: path + [.member, .field("value")],
                    description: memberDescription(value), collectionMember: true, configuredMemberName: named) {
                    tags += child.tags; nodes = child.children; bodyTypeName = child.bodyTypeName ?? value.typeName
                }
            case .structure:
                if body.kind == .enumeration {
                    nodes = try enumChildren(body, path: path)
                } else {
                    for property in children[body.path] ?? [] {
                        guard let source = property.sourceName else { continue }
                        if let child = try node(property, title: property.primaryName, path: path + [.field(source)],
                            description: SBJSemanticDescription.property(property), collectionMember: false, configuredMemberName: false) { nodes.append(child) }
                    }
                }
            case .leaf: break
            }
            if collectionMember, configuredMemberName, kind == .structure, !SBJCollectionItemIdentification.hasDeclaredName(body.declaredType) {
                declarations.append(.init(title: "name", path: path + [.memberName], type: "String?", description: SBJSemanticMessages.memberNameDescription, info: nil, cases: [], kind: .leaf, semanticDeclaration: nil))
                nodes.append(.init(title: "name", tags: "o", children: []))
            }
            if kind == .structure, nodes.isEmpty, !optional, body.cases.isEmpty, !collectionMember {
                declarations.removeLast()
                return nil
            }
            return .init(title: title, aliases: Self.aliases(title, info), tags: tags, children: nodes, bodyTypeName: bodyTypeName)
        }

        func memberDescription(_ declaration: SBJStructuralSemanticDeclaration) -> String {
            SBJSemanticDescription.join([SBJSemanticDescription.type(declaration.declaredType), SBJSemanticDescription.rules(declaration.constraints)])
        }

        private struct PayloadKey: Hashable { let name: String; let type: ObjectIdentifier }
        mutating func enumChildren(_ body: SBJStructuralSemanticDeclaration, path: [Step]) throws -> [SBJKeyPathSchema.Node] {
            var groups: [(name: String, declaration: SBJStructuralSemanticDeclaration, cases: [String])] = []
            var indices: [PayloadKey: Int] = [:]
            let payloads = children[body.path] ?? []
            for item in body.cases {
                for payload in payloads {
                    guard case .enumPayload(let owner, let name)? = payload.path.last, owner == item.sourceName else { continue }
                    let key = PayloadKey(name: name, type: ObjectIdentifier(payload.declaredType))
                    if let index = indices[key] { groups[index].cases.append(owner) }
                    else { indices[key] = groups.count; groups.append((name, payload, [owner])) }
                }
            }
            var result: [SBJKeyPathSchema.Node] = []
            for group in groups {
                let title = groups.filter { $0.name == group.name }.count > 1 ? group.name + " " + group.cases.joined(separator: "/") : group.name
                if let child = try node(group.declaration, title: title, path: path + [.enumPayload(group.cases, group.name)],
                    description: SBJSemanticDescription.join([SBJSemanticDescription.type(group.declaration.declaredType), SBJSemanticMessages.casesDescription(group.cases)]),
                    collectionMember: false, configuredMemberName: false) { result.append(child) }
            }
            return result
        }
    }
}
