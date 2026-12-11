import Foundation
import SBJLocalization
import SBJStructure

public enum SBJSemanticReadOperation: String, CaseIterable, Sendable {
	case read, describe, children, count, keys
}

public enum SBJSemanticReadError: LocalizedError, Equatable, Sendable {
	case graphTooDeep(String)
	case duplicatePath(String)
	case noDocument
	case inconsistentPayload(String)

	public var errorDescription: String? {
		switch self {
		case .graphTooDeep(let path): SBJSemanticMessages.graphTooDeep(path)
		case .duplicatePath(let path): SBJSemanticMessages.duplicatePath(path)
		case .noDocument: SBJSemanticMessages.noDocument
		case .inconsistentPayload(let path): SBJSemanticMessages.inconsistentPayload(path)
		}
	}
}

/// A field key selects an immediate declared child; collection keys select a member.
public enum SBJSemanticKey: Sendable, Equatable {
    case field(String)
    case name(String)
    case ordinal(Int)
    case contentContains(String)
    case contentEquals(String)
}

/// Resolves paths against the immutable snapshot and shared declarations.
public struct SBJSemanticReadSnapshot: Sendable {

	public struct Entry: Sendable, Equatable {
		/// Internal traversal identity, for diagnostics and tests, not model input.
		public let path: String
		public let title: String
		public let swiftType: String
		public let kind: String
		public let aliases: [String]
		public let depth: Int
		/// One-based position for array members only.
		public let position: Int?
		public let childCount: Int
		public let count: Int?
	}

	private struct Node: Sendable {
		let path: String
		let name: String
		var title: String
		let swiftType: String
		let kind: Kind
		var description: String
		var value: SBJSemanticValue?
		var children: [Node]
		var nomenclature: SBJNomenclature? = nil
		var position: Int? = nil
		var dictionaryKey: String? = nil
		var hasMemberTitle = false
        var mutationComponent: String? = nil
		var caseMetadata: SBJSemanticValue? = nil
		var optionalCount: Int? = nil
        var optionalMemberName: String? = nil
		var hasContent: Bool? = nil

		enum Kind: String, Sendable {
			case object, array, set, dictionary, entry, associatedEnum, payload, scalar, absent, presentationOnly, unavailable
			var isCollection: Bool { self == .array || self == .set || self == .dictionary }
		}

		var count: Int? {
			if let optionalCount { return optionalCount }
			return kind.isCollection ? children.count : nil
		}

		var readValue: SBJSemanticValue {
			if let value { return value }
			if kind.isCollection { return .array(children.map(\.readValue)) }
			return .object(Dictionary(uniqueKeysWithValues: children.filter { $0.name != SBJSemanticReadSnapshot.memberNameKey }.map { ($0.name, $0.readValue) }))
		}

		var metadata: SBJSemanticValue {
			.object([
				"title": .text(nomenclature?.nonEmptyTitle ?? title),
				"summary": nomenclature?.summary.map(SBJSemanticValue.text) ?? .null,
				"details": nomenclature?.details.map(SBJSemanticValue.text) ?? .null,
				"aliases": .array((nomenclature?.aliases ?? []).map(SBJSemanticValue.text))
			])
		}
	}

	public let rootType: String
    let traversalOptions: SBJTraversalOptions
	public let entries: [Entry]
	private let root: Node
	private let staticStructure: SBJStaticReadStructure
	public var declarationCount: Int { staticStructure.declarations.count }
    /// Searchable declarations in the model-facing path representation.
    public let semanticIndex: SBJAISemanticIndex
    /// Property and semantic-method declarations for guided reasoning.
    public let guidedSemanticIndex: SBJAISemanticIndex
    /// Authoritative semantic declarations, including explicit collection layers.
    public var semanticCatalog: SBJStructuralSemanticCatalog { staticStructure.catalog }
	public var maximumDepth: Int { entries.map(\.depth).max() ?? 0 }

	public init<Root>(instance: Root, traversalOptions: SBJTraversalOptions = .all) throws {
		let rootType = Swift.type(of: instance as Any)
		self.rootType = String(describing: rootType)
        self.traversalOptions = traversalOptions
		let root = try Self.build(instance as Any, type: rootType, path: "$", name: "$",
								  title: (rootType as? any SBJNomenclatureProviding.Type)?.nomenclature.nonEmptyTitle ?? String(describing: rootType),
								  description: SBJSemanticDescription.type(rootType), constraints: [], hints: [], depth: 0, traversalOptions: traversalOptions)
		var entries: [Entry] = []
		var paths = Set<String>()
		func collect(_ node: Node, depth: Int) throws {
			guard paths.insert(node.path).inserted else { throw SBJSemanticReadError.duplicatePath(node.path) }
			func folded(_ text: String) -> String {
				text.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
			}
			var seen = Set([folded(node.title)])
			let aliases = (node.nomenclature?.aliases ?? []).filter { !$0.isEmpty && seen.insert(folded($0)).inserted }
			entries.append(.init(path: node.path, title: node.title,
								 swiftType: node.swiftType, kind: node.kind.rawValue, aliases: aliases,
								 depth: depth, position: node.position, childCount: node.children.count, count: node.count))
			for child in node.children { try collect(child, depth: depth + 1) }
		}
		try collect(root, depth: 0)
		self.entries = entries
		self.root = root
		let staticStructure = try SBJStaticReadStructure(type: rootType, traversalOptions: traversalOptions)
        self.staticStructure = staticStructure
        let index = SBJAISemanticIndex(structure: staticStructure)
        self.semanticIndex = index
        self.guidedSemanticIndex = index.includingMethods(from: staticStructure.catalog)
	}

    public var documentValue: SBJSemanticValue { root.readValue }

    /// Method results must be readable values, not opaque placeholder objects.
    var hasUnreadableValue: Bool {
        func unreadable(_ node: Node) -> Bool {
            node.kind == .unavailable || node.kind == .presentationOnly || node.children.contains(where: unreadable)
        }
        return unreadable(root)
    }

    public var schemaRoot: SBJKeyPathSchema.Node? { staticStructure.schemaRoot }

    func declaredName(for path: [SBJStaticReadStructure.Step]) -> String? {
        staticStructure.declarations.first { $0.path == path }?.title
    }

    /// Walk the declared shape and the corresponding runtime node together.
    /// A missing optional or inactive payload does not prevent a metadata read.
    public func modelQuery(_ operation: SBJSemanticReadOperation, keyPath: [SBJSemanticKey],
                           childrenOffset: Int = 0, childrenLimit: Int? = nil) throws -> SBJSemanticReadResult {
        try query(operation, keys: keyPath.map { .typed($0) }, childrenOffset: childrenOffset, childrenLimit: childrenLimit, resolved: nil)
    }

    /// Interpret generated string keys in the context of the node being traversed.
    func modelQuery(_ operation: SBJSemanticReadOperation, stringKeyPath: [String]) throws -> SBJSemanticReadResult {
        try query(operation, keys: stringKeyPath.map { .text($0) }, childrenOffset: 0, childrenLimit: nil, resolved: nil)
    }

    /// Use the identical resolver as readValue. Synthetic names, keys, absent
    /// values and non-leaves cannot become mutation targets.
    func resolveLeaf(_ keyPath: [String]) throws -> (location: [String], title: String) {
        var target: (location: [String], title: String)?
        let result = try query(.read, keys: keyPath.map { .text($0) }, childrenOffset: 0, childrenLimit: nil) { node, location in
            if node.kind == .scalar, let location, !location.isEmpty {
                target = (location, node.title)
            }
        }
        guard let target else {
            if case .value = result { throw SBJLeafMutationError.notLeaf }
            throw SBJLeafMutationError.resolution(result)
        }
        return target
    }

    /// Resolve a collection or optional using the same path negotiation as reads.
    func resolveCollection(_ keyPath: [String]) throws -> [String] {
        var target: [String]?
        let result = try query(.read, keys: keyPath.map { .text($0) }, childrenOffset: 0, childrenLimit: nil) { node, location in
            if node.kind.isCollection || node.optionalCount != nil { target = location }
        }
        if let target, !target.isEmpty { return target }
        if case .value = result { throw SBJStructuralCollectionOperationError.unsupportedOperation }
        throw SBJLeafMutationError.resolution(result)
    }

    func resolveCollectionMember(_ keyPath: [String], member: String, parent: [String]) throws -> String {
        var target: [String]?
        let result = try query(.read, keys: (keyPath + [member]).map { .text($0) }, childrenOffset: 0, childrenLimit: nil) { _, location in
            target = location
        }
        if let target, target.count == parent.count + 1, target.starts(with: parent), let last = target.last { return last }
        if case .value = result { throw SBJStructuralCollectionOperationError.missingElement }
        throw SBJLeafMutationError.resolution(result)
    }

    private static let containsPrefix = "where content has:"
    private static let equalsPrefix = "where content is:"
    private static let literalPrefix = "literal:"

    private static func escapedMemberKey(_ key: String) -> String {
        key == "*" || [containsPrefix, equalsPrefix, literalPrefix].contains(where: { key.hasPrefix($0) }) ? literalPrefix + key : key
    }

    private static func contentMatches(_ node: Node, text: String, exact: Bool) -> Bool {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if node.kind == .entry {
            return node.children.first(where: { $0.name == "value" }).map { contentMatches($0, text: text, exact: exact) } ?? false
        }
        if node.kind == .scalar, let label = node.value?.label {
            return exact ? label == text : label.range(of: text, options: [.caseInsensitive], locale: Locale(identifier: "en_US_POSIX")) != nil
        }
        return node.children.contains { $0.name != memberNameKey && contentMatches($0, text: text, exact: exact) }
    }

    private static func foldName(_ name: String) -> String {
        name.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func sameName(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.caseInsensitive], locale: Locale(identifier: "en_US_POSIX")) == .orderedSame
    }

    private func matchingFields(_ name: String, in fields: [SBJStaticReadStructure.Declaration]) -> [SBJStaticReadStructure.Declaration] {
        let exact = fields.filter { $0.title == name }
        if !exact.isEmpty { return exact }
        let primary = fields.filter { Self.sameName($0.title, name) }
        if !primary.isEmpty { return primary }
        return fields.filter { field in
            if (field.info?.aliases ?? []).contains(where: { Self.sameName($0, name) }) { return true }
            if case .field(let source)? = field.path.last { return Self.sameName(source, name) }
            return false
        }
    }

    private enum QueryKey {
        case typed(SBJSemanticKey)
        case text(String)
        var isLiteralMember: Bool {
            if case .text(let value) = self { return value.hasPrefix("literal:") }
            return false
        }
    }

    private func query(_ operation: SBJSemanticReadOperation, keys: [QueryKey],
                       childrenOffset: Int, childrenLimit: Int?,
                       resolved: ((Node, [String]?) -> Void)?) throws -> SBJSemanticReadResult {
        var location: [String]? = []
        typealias Step = SBJStaticReadStructure.Step
        var path: [Step] = []
        var node: Node? = root
        let declarations = staticStructure.declarations
        var declaration = declarations.first { $0.path.isEmpty }
        // The model schema describes dictionary values directly. The public
        // typed API retains explicit key/value entry fields for Swift callers.
        let modelPath = keys.contains { if case .text = $0 { return true }; return false }
        var status: SBJSemanticReadResult.State?
        func failure(_ message: String) -> SBJSemanticReadResult { .error(message) }
        func immediate(_ parent: [Step]) -> [SBJStaticReadStructure.Declaration] {
            declarations.filter {
                $0.path.count == parent.count + 1 && Array($0.path.dropLast()) == parent && $0.path.last != .member
            }
        }
        func select(_ step: Step, from parent: Node) -> Node? {
            switch step {
            case .field(let name): return parent.children.first { $0.name == name }
            case .memberName: return parent.children.first { $0.name == Self.memberNameKey }
            case .enumPayload(let cases, let name):
                guard let active = parent.children.first(where: { $0.name == "caseName" })?.value?.label,
                      cases.contains(active) else { return nil }
                return parent.children.first(where: { $0.name == "payload" })?.children.first { $0.name == name }
            case .member: return nil
            }
        }
        func declared(_ path: [Step]) -> SBJStaticReadStructure.Declaration? {
            declarations.first { $0.path == path }
        }
        func memberPath(_ parent: [Step], kind: SBJStaticReadStructure.Kind?) -> [Step] {
            let member = parent + [.member]
            return modelPath && kind == .dictionary ? member + [.field("value")] : member
        }
        // Does this component address a structural child rather than select
        // a member? Set layers are transparent in generated structural paths.
        func matchesMemberField(_ name: String, parent: [Step], kind: SBJStaticReadStructure.Kind?) -> Bool {
            var candidate = memberPath(parent, kind: kind)
            while declared(candidate)?.kind == .set && modelPath { candidate.append(.member) }
            return !matchingFields(name, in: immediate(candidate)).isEmpty
        }
        func enterMember(kind: SBJStaticReadStructure.Kind?) {
            path = memberPath(path, kind: kind)
            if modelPath, kind == .dictionary, let entry = node {
                node = select(.field("value"), from: entry)
                if node == nil { location = nil; status = .missing }
            }
            declaration = declared(path)
        }
        func memberKeys(_ collection: Node) -> SBJSemanticReadResult.CollectionKeys {
            let names = collection.children.map { $0.dictionaryKey ?? $0.title }
            let counts = Dictionary(names.map { (Self.foldName($0), 1) }, uniquingKeysWith: +)
            var members: [SBJSemanticReadResult.MemberKey] = []
            for (child, name) in zip(collection.children, names) {
                let key: String
                if let position = child.position,
                   counts[Self.foldName(name), default: 0] > 1 || (name.hasPrefix("@") && Int(name.dropFirst()) != nil) || !child.hasMemberTitle {
                    key = "@\(position)"
                } else if counts[Self.foldName(name), default: 0] == 1, child.dictionaryKey != nil || child.hasMemberTitle || (collection.kind == .set && child.kind == .scalar && child.value?.label != nil) {
                    key = Self.escapedMemberKey(name)
                } else { continue }
                members.append(.init(key: key, title: key == child.title ? nil : child.title))
            }
            if collection.kind != .array { members.sort { $0.key < $1.key } }
            return .init(members: members, unaddressableCount: collection.children.count - members.count)
        }
        func memberRequired(_ collection: Node, at index: Int, action: SBJSemanticReadResult.KeyAction, reason: String) -> SBJSemanticReadResult {
            .memberRequired(.init(action: action, keyPosition: index + 1, 
                                  available: memberKeys(collection), reason: reason))
        }
        for (index, component) in keys.enumerated() {
            // A named optional is transparent by default; a caller may also
            // explicitly select its sole member. A real field wins over an
            // implicit text selector to avoid shadowing a declared property.
            if let current = node, let member = current.optionalMemberName, current.optionalCount == 1 {
                let explicit: Bool
                switch component {
                case .typed(.name(let name)): explicit = Self.sameName(name, member)
                case .text(let text):
                    let literal = text.hasPrefix(Self.literalPrefix)
                    let name = literal ? String(text.dropFirst(Self.literalPrefix.count)) : text
                    explicit = Self.sameName(name, member) && (literal || (!current.kind.isCollection && matchingFields(name, in: immediate(path)).isEmpty))
                default: explicit = false
                }
                if explicit {
                    // Do not allow a second selector for this same wrapper.
                    node?.optionalMemberName = nil
                    node?.optionalCount = nil
                    continue
                }
            }
            if node?.kind == .absent { node = nil; status = .unset }
            // Structural metadata paths omit set selectors. Walk those
            // layers statically without choosing an arbitrary live member.
            if modelPath, operation == .describe, case .text(let text) = component,
               !component.isLiteralMember, declaration?.kind == .set {
                var candidate = path + [.member]
                while declared(candidate)?.kind == .set { candidate.append(.member) }
                let kind = declared(candidate)?.kind
                if !matchingFields(text, in: immediate(candidate)).isEmpty ||
                   (text == "*" && (kind == .array || kind == .dictionary)) {
                    path = candidate
                    declaration = declared(path)
                    node = nil
                    location = nil
                }
            }
            let containerKind = declaration?.kind
            let declaredCollection = containerKind == .array || containerKind == .dictionary || containerKind == .set
            let key: SBJSemanticKey
            switch component {
            case .typed(let typed): key = typed
            case .text(let text):
                if node?.kind.isCollection == true {
                    if text.hasPrefix(Self.literalPrefix) {
                        key = .name(String(text.dropFirst(Self.literalPrefix.count)))
                    } else if text.hasPrefix(Self.containsPrefix) {
                        key = .contentContains(String(text.dropFirst(Self.containsPrefix.count)))
                    } else if text.hasPrefix(Self.equalsPrefix) {
                        key = .contentEquals(String(text.dropFirst(Self.equalsPrefix.count)))
                    } else if node?.kind == .array, text.hasPrefix("@"), let ordinal = Int(text.dropFirst()) {
                        key = .ordinal(ordinal)
                    } else { key = .name(text) }
                } else if text == "*" && (operation == .describe || declaredCollection) {
                    key = .name(text)
                } else if modelPath, node == nil, declaredCollection {
                    // A collection with no live value cannot resolve a concrete member.
                    key = .name(text)
                } else { key = .field(text) }
            }
            switch key {
            case .field(let name):
                if let current = node, current.kind.isCollection, operation == .read || operation == .keys {
                    return memberRequired(current, at: index, action: .insert, reason: SBJSemanticMessages.insertMember)
                }
                let direct = matchingFields(name, in: immediate(path))
                let shape = operation == .describe && direct.isEmpty ? matchingFields(name, in: immediate(path + [.member])) : []
                let candidates = direct.isEmpty ? shape : direct
                guard candidates.count == 1, let next = candidates.first, let step = next.path.last else {
                    return failure(candidates.isEmpty ? "Unknown immediate field \(name) at component \(index + 1)." : "Ambiguous field \(name).")
                }
                if !shape.isEmpty { node = nil }
                if let current = node {
                    node = select(step, from: current)
                    if node == nil {
                        if case .enumPayload = step { status = .inactive }
                        else { status = .missing }
                    }
                }
                if let component = node?.mutationComponent { if !component.isEmpty { location?.append(component) } }
                else { location = nil }
                path = next.path
                declaration = next
            case .name, .ordinal, .contentContains, .contentEquals:
                if case .name("*") = key, operation == .describe, !keys[index].isLiteralMember {
                    guard containerKind == .array || containerKind == .dictionary || (!modelPath && containerKind == .set) else {
                        return failure(SBJSemanticMessages.notCollection)
                    }
                    node = nil
                    location = nil
                    enterMember(kind: containerKind)
                    continue
                }
                guard let current = node else { return .status(status ?? .missing) }
                guard current.kind.isCollection else { return failure(SBJSemanticMessages.expectedField(index + 1)) }
                if case .name("*") = key, !keys[index].isLiteralMember {
                    // A wildcard in a generated path belongs to an array or
                    // dictionary. A preceding set needs an explicit live key.
                    if modelPath, current.kind == .set {
                        return memberRequired(current, at: index, action: .insert, reason: SBJSemanticMessages.insertMember)
                    }
                    return memberRequired(current, at: index, action: .replace, reason: SBJSemanticMessages.replaceMember)
                }
                let matches: [Node]
                switch key {
                case .name(let name):
                    if current.kind == .dictionary {
                        let byKey = current.children.filter { $0.dictionaryKey.map { Self.sameName($0, name) } == true }
                        matches = byKey.isEmpty ? current.children.filter { $0.hasMemberTitle && Self.sameName($0.title, name) } : byKey
                    } else {
                        matches = current.children.filter { Self.sameName($0.title, name) && ($0.hasMemberTitle || ($0.kind == .scalar && $0.value?.label != nil)) }
                    }
                case .ordinal(let ordinal):
                    guard current.kind == .array else { return failure(SBJSemanticMessages.invalidOrdinal) }
                    matches = current.children.filter { $0.position == ordinal }
                case .contentContains(let text):
                    matches = current.children.filter { Self.contentMatches($0, text: text, exact: false) }
                case .contentEquals(let text):
                    matches = current.children.filter { Self.contentMatches($0, text: text, exact: true) }
                case .field: matches = []
                }
                guard matches.count == 1 else {
                    // A numeric string at a collection may be a genuine member name.
                    // Only after lookup fails, check whether it is a declared member field.
                    if matches.isEmpty, case .name(let name) = key, matchesMemberField(name, parent: path, kind: containerKind) {
                        return memberRequired(current, at: index, action: .insert, reason: SBJSemanticMessages.insertMember)
                    }
                    return memberRequired(current, at: index, action: .replace, reason: matches.isEmpty ? SBJSemanticMessages.replaceMember : SBJSemanticMessages.ambiguousMember)
                }
                node = matches[0]
                if let component = node?.mutationComponent { if !component.isEmpty { location?.append(component) } }
                else { location = nil }
                enterMember(kind: containerKind)
            }
        }
        if operation == .describe, let declaration { return .description(declaration.metadata) }
        guard let node else { return .status(status ?? .missing) }
        resolved?(node, location)
        let state: SBJSemanticReadResult.State? = node.kind == .absent ? .unset : ((operation == .read && node.hasContent == false) || (operation == .count && node.kind.isCollection && node.children.isEmpty) ? .empty : nil)
        let memberCount = node.optionalCount != nil && node.kind.isCollection ? node.children.count : nil
        switch operation {
        case .read:
            return .value(.init(value: node.readValue, title: node.title, state: state, count: node.count, memberCount: memberCount))
        case .describe:
            var metadata: [String: SBJSemanticValue] = ["title": .text(node.title), "type": .text(node.swiftType),
                "description": .text(node.description), "nomenclature": node.metadata]
            if let cases = node.caseMetadata { metadata["cases"] = cases }
            return .description(.object(metadata))
        case .count:
            guard let count = node.count else { return failure(SBJSemanticMessages.notCountable) }
            return .count(.init(title: node.title, count: count, memberCount: memberCount, state: state))
        case .keys:
            if node.kind == .absent { return .status(.unset) }
            if !node.kind.isCollection, let name = node.optionalMemberName {
                return .keys(.init(members: [.init(key: Self.escapedMemberKey(name), title: nil)], unaddressableCount: 0))
            }
            guard node.kind.isCollection else { return failure(SBJSemanticMessages.notCollection) }
            return .keys(memberKeys(node))
        case .children:
            let children: [SBJSemanticReadResult.Child]
            if node.kind.isCollection {
                let counts = Dictionary(node.children.map { ($0.dictionaryKey ?? $0.title, 1) }, uniquingKeysWith: +)
                children = node.children.map { child in
                    let name = child.dictionaryKey ?? child.title
                    let key = Self.escapedMemberKey(name)
                    return .member(key: key, title: key == child.title ? nil : child.title,
                                   ordinal: child.position, ambiguous: counts[name, default: 0] > 1)
                }
            } else {
                children = immediate(path).compactMap { child in
                    guard let step = child.path.last, select(step, from: node) != nil else { return nil }
                    return .field(title: child.title)
                }
            }
            let start = min(max(0, childrenOffset), children.count)
            let page = children.dropFirst(start).prefix(max(1, childrenLimit ?? children.count))
            let end = start + page.count
            return .children(.init(title: node.title, members: Array(page), total: children.count,
                                   nextOffset: end < children.count ? end : nil, state: state, memberCount: memberCount))
        }
    }

	public var paths: [String] { entries.map(\.path) }
	private static func path(_ parent: String, _ component: String) -> String {
		parent + "/" + component.replacingOccurrences(of: "~", with: "~0").replacingOccurrences(of: "/", with: "~1")
	}

	private static func typeName(_ type: Any.Type) -> String {
		switch SBJStructuralType.container(of: type) {
		case .optional(let wrapped)?: return typeName(wrapped) + "?"
		case .array(let element)?: return "[\(typeName(element))]"
		case .set(let element)?: return "Set<\(typeName(element))>"
		case .dictionary(let key, let value)?: return "[\(typeName(key)):\(typeName(value))]"
		case nil: return String(describing: type)
		}
	}

	private static func typeNomenclature(_ type: Any.Type) -> SBJNomenclature? {
		if case .optional(let wrapped)? = SBJStructuralType.container(of: type) { return typeNomenclature(wrapped) }
		return (type as? any SBJNomenclatureProviding.Type)?.nomenclature
	}

	private static let memberNameKey = "$memberName"

	private static func addMemberName(to node: inout Node, title: String?, type: Any.Type) {
        var type = type
        while case .optional(let wrapped)? = SBJStructuralType.container(of: type) { type = wrapped }
        guard !SBJCollectionItemIdentification.hasDeclaredName(type) else { return }
		guard node.kind == .object || node.kind == .associatedEnum else { return }
		guard !node.children.contains(where: { $0.name == "name" }) else { return }
		// Use a reserved internal path that cannot collide with a Swift property.
		node.children.append(.init(path: path(node.path, memberNameKey), name: memberNameKey,
								   title: "name", swiftType: "String?", kind: title == nil ? .absent : .scalar,
								   description: SBJSemanticMessages.memberNameDescription, value: title.map(SBJSemanticValue.text) ?? .null, children: []))
	}

	private static func memberTitle(_ value: Any, type: Any.Type, hints: [SBJPropertyHint]) -> String? {
		if case .optional(let wrapped)? = SBJStructuralType.container(of: type),
		   let container = value as? any SBJStructuralValueContainer {
			guard let child = container.sbjStructuralChildren(itemTitleKey: nil, itemIdentifierKey: nil).first else { return nil }
			return memberTitle(child.value, type: wrapped, hints: hints)
		}
		return SBJCollectionItemIdentification.configuredTitle(for: value, itemTitleKey: SBJStructuralCollectionKeys.title(in: hints))
			?? SBJCollectionItemIdentification.declaredName(for: value)
	}

	private static func build(_ value: Any, type: Any.Type, path: String, name: String, title: String,
							  description: String, constraints: [SBJPropertyConstraint], hints: [SBJPropertyHint], depth: Int, traversalOptions: SBJTraversalOptions) throws -> Node {
		guard depth < 128 else { throw SBJSemanticReadError.graphTooDeep(path) }
		var type = type
		var value = value
		let declaredType = typeName(type)
		let optionalCount = SBJStructuralType.optionalPresence(of: value).count
        var optionalMemberName: String?
        var isOuterOptional = true
		// Optional wrappers have no address of their own. Nil is a real value,
		// not an empty collection, a zero, or an unavailable field.
		while case .optional(let wrapped)? = SBJStructuralType.container(of: type) {
			guard let container = value as? any SBJStructuralValueContainer,
				  let child = container.sbjStructuralChildren(itemTitleKey: isOuterOptional ? SBJStructuralCollectionKeys.optionalTitle(in: hints) : nil, itemIdentifierKey: nil).first else {
				return .init(path: path, name: name, title: title, swiftType: declaredType, kind: .absent,
							 description: description, value: .null, children: [], nomenclature: typeNomenclature(type), optionalCount: optionalCount, hasContent: false)
			}
            if isOuterOptional { optionalMemberName = child.title.isEmpty ? nil : child.title }
            isOuterOptional = false
			value = child.value
			type = wrapped
		}
		let contentPresence = (value as? any HasContentCheckable)?.hasContent
		func node(_ kind: Node.Kind, value: SBJSemanticValue? = nil, children: [Node] = []) -> Node {
			var result = Node(path: path, name: name, title: title, swiftType: declaredType, kind: kind,
							  description: description, value: value, children: children, nomenclature: typeNomenclature(type),
							  optionalCount: optionalCount, optionalMemberName: optionalMemberName, hasContent: contentPresence)
			if let enumeration = type as? any SBJEnumCaseIdentifiable.Type {
				result.caseMetadata = .array(enumeration.sbjCaseNames.map { name in
					let info = enumeration.sbjCaseNomenclature(for: name)
					return .object(["name": .text(name), "title": .text(info?.nonEmptyTitle ?? name),
									"summary": info?.summary.map(SBJSemanticValue.text) ?? .null,
									"details": info?.details.map(SBJSemanticValue.text) ?? .null,
									"aliases": .array((info?.aliases ?? []).map(SBJSemanticValue.text))])
				})
			}
			return result
		}

		if let atomic = value as? any SBJAtomicStructuralValue {
			return node(.scalar, value: .text(atomic.presentedValue))
		}
		if let structured = value as? any SBJStructured {
			return try node(.object, children: objectChildren(structured, parent: path, depth: depth + 1, traversalOptions: traversalOptions))
		}
		if let container = value as? any SBJStructuralValueContainer,
		   let containerType = SBJStructuralType.container(of: type) {
			let parts = container.sbjStructuralChildren(itemTitleKey: SBJStructuralCollectionKeys.title(in: hints),
                itemIdentifierKey: SBJStructuralCollectionKeys.identifier(in: constraints),
                identityKeyPath: SBJStructuralCollectionKeys.identityKeyPath(in: hints))
			let projection = SBJConstraintProjection(constraints)
			switch containerType {
			case .array(let elementType), .set(let elementType):
				let isSet: Bool
				if case .set = containerType { isSet = true } else { isSet = false }
				let children = try parts.enumerated().map { index, child -> Node in
					var item = try build(child.value, type: elementType, path: Self.path(path, String(index)), name: String(index),
										 title: isSet ? "Member \(index + 1)" : "Item \(index + 1)",
										 description: SBJSemanticDescription.join([SBJSemanticDescription.type(elementType), SBJSemanticDescription.rules(projection.collectionElement.constraints)]),
										 constraints: projection.collectionElement.constraints, hints: [], depth: depth + 1, traversalOptions: traversalOptions)
					if let label = memberTitle(child.value, type: elementType, hints: hints), !label.isEmpty {
                        item.title = label
                        item.hasMemberTitle = true
                    } else if let label = item.value?.label { item.title = label }
					// Array positions are semantic; set traversal positions are not.
					item.position = isSet ? nil : index + 1
                    item.mutationComponent = child.location
					if SBJStructuralCollectionKeys.title(in: hints) != nil {
                        addMemberName(to: &item, title: memberTitle(child.value, type: elementType, hints: hints), type: elementType)
                    }
					return item
				}
				return node(isSet ? .set : .array, children: children)
			case .dictionary(let keyType, let valueType):
				// The canonical traversal supplies the original typed key, not
				// the display string as a substitute for the key.
				let keyLabels = parts.map { child in
					keyType == Data.self ? nil : child.dictionaryKey.flatMap { SBJSemanticScalarReading.value($0, type: keyType)?.label }
				}
				let labelCounts = Dictionary(keyLabels.compactMap { $0 }.map { ($0, 1) }, uniquingKeysWith: +)
				let children = try parts.enumerated().map { index, child -> Node in
					guard let key = child.dictionaryKey else { throw SBJSemanticReadError.inconsistentPayload("Dictionary key at \(path), entry \(index)") }
					let label = keyLabels[index]
					// Namespace key-based and ordinal fallback components, and
					// use ordinals when distinct typed keys have identical labels.
					let component: String
					if let label, labelCounts[label] == 1 { component = "key:" + label }
					else { component = "entry:\(index)" }
					let entryPath = Self.path(path, component)
					let keyNode = try build(key, type: keyType, path: Self.path(entryPath, "key"), name: "key", title: "Key",
											description: SBJSemanticDescription.join([SBJSemanticDescription.type(keyType), SBJSemanticDescription.rules(projection.dictionaryKey.constraints)]),
											constraints: projection.dictionaryKey.constraints, hints: [], depth: depth + 1, traversalOptions: traversalOptions)
					var valueNode = try build(child.value, type: valueType, path: Self.path(entryPath, "value"), name: "value", title: "Value",
											  description: SBJSemanticDescription.join([SBJSemanticDescription.type(valueType), SBJSemanticDescription.rules(projection.dictionaryValue.constraints)]),
											  constraints: projection.dictionaryValue.constraints, hints: [], depth: depth + 1, traversalOptions: traversalOptions)
					let memberName = SBJCollectionItemIdentification.configuredTitle(for: child.value, itemTitleKey: SBJStructuralCollectionKeys.title(in: hints))
                    let title = child.title
					valueNode.mutationComponent = ""
                    if SBJStructuralCollectionKeys.title(in: hints) != nil {
                        addMemberName(to: &valueNode, title: memberName, type: valueType)
                    }
					return Node(path: entryPath, name: component, title: title, swiftType: "Entry<\(typeName(keyType)),\(typeName(valueType))>",
								kind: .entry, description: SBJSemanticMessages.dictionaryEntryDescription, value: nil,
								children: [keyNode, valueNode], nomenclature: typeNomenclature(valueType), dictionaryKey: label, hasMemberTitle: memberName != nil || (label != nil && label != title), mutationComponent: child.location)
				}
				return node(.dictionary, children: children)
			case .optional: break // Already unwrapped above.
			}
		}
		if let associated = value as? any SBJStructuredEnum {
			return try node(.associatedEnum, children: associatedChildren(associated, parent: path, depth: depth + 1, traversalOptions: traversalOptions))
		}
		if let scalar = SBJSemanticScalarReading.value(value, type: type) { return node(.scalar, value: scalar) }
		if let presentation = value as? any SBJTextPresentable {
			return node(.presentationOnly, value: .object(["presentationOnly": .text(presentation.presentedValue)]))
		}
		return node(.unavailable, value: .object(["unavailable": .text(SBJSemanticMessages.unavailableValue(type))]))
	}

	private static func objectChildren<Root: SBJStructured>(_ root: Root, parent: String, depth: Int, traversalOptions: SBJTraversalOptions) throws -> [Node] {
		try SBJStructuralTraversal.definition(of: Root.self, options: traversalOptions).map { declaration in
			let property = declaration.metadata
			var child = try build(property.value(in: root), type: property.valueType, path: path(parent, property.sourceName),
								  name: property.sourceName, title: property.displayName,
								  description: SBJSemanticDescription.property(property), constraints: property.constraints, hints: property.hints, depth: depth, traversalOptions: traversalOptions)
			child.nomenclature = property.info ?? child.nomenclature
            child.mutationComponent = declaration.locationComponent
			return child
		}
	}

	private static func associatedChildren<Root: SBJStructuredEnum>(_ root: Root, parent: String, depth: Int, traversalOptions: SBJTraversalOptions) throws -> [Node] {
		let caseName = root.sbjCaseName
		let info = Root.sbjCaseNomenclature(for: caseName)
		let tag = Node(path: path(parent, "caseName"), name: "caseName", title: "Active case", swiftType: "String", kind: .scalar,
					   description: SBJSemanticDescription.join([SBJSemanticMessages.enumCaseDescription, SBJSemanticDescription.nomenclature(info)]), value: .text(caseName), children: [], nomenclature: info)
		guard let active = Root.sbjAssociatedCases.first(where: { $0.matches(root) }) else { return [tag] }
		let parts = root.sbjActiveAssociatedChildren()
		guard parts.count == active.associatedValues.count,
			  zip(active.associatedValues, parts).allSatisfy({ $0.0.name == $0.1.title }) else {
			throw SBJSemanticReadError.inconsistentPayload(parent)
		}
		guard !parts.isEmpty else { return [tag] }
		let payloadPath = path(parent, "payload")
		let payload = try zip(active.associatedValues, parts).map { property, part in
			try build(part.value, type: property.valueType, path: path(payloadPath, property.name), name: property.name,
					  title: property.name, description: SBJSemanticDescription.type(property.valueType), constraints: [], hints: [], depth: depth + 1, traversalOptions: traversalOptions)
		}
		return [tag, .init(path: payloadPath, name: "payload", title: info?.nonEmptyTitle ?? caseName,
						   swiftType: "\(Root.self).\(caseName) payload", kind: .payload,
						   description: SBJSemanticDescription.nomenclature(info), value: nil, children: payload, nomenclature: info)]
	}
}
