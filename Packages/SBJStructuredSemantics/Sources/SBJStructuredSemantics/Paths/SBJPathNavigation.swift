import SBJLocalization
import SBJStructure

/// Strict navigation of the shared declaration catalog and, when explicitly
/// supplied, one synchronous value snapshot. This is not a resolution search.
/// Exact semantic paths remain distinct from structural declaration paths and runtime identities.
public struct SBJPathNavigation {
	public enum Source {
		case declarations
		case snapshot(Any)
	}

	public struct Node {
		public let declaration: SBJStructuralSemanticDeclaration
		public let occurrence: SBJStructuralSemanticOccurrence?
		/// A case is a virtual structural node. Its occurrence is the owning
		/// enumeration, not an independently assignable payload value.
		public let enumCase: SBJStructuralSemanticCase?
		public var hasValue: Bool { enumCase == nil && declaration.hasValue }
		public var hasChildren: Bool {
			enumCase?.hasChildren ?? declaration.hasChildren
		}

		/// Structurally supported ownership operations, not authorization or
		/// a guarantee that a particular candidate will satisfy constraints.
		public var supportedOwnershipOperations: Set<SBJCollectionOperationKind> {
			guard enumCase == nil, (!declaration.isAtomic || declaration.kind == .optional), let occurrence,
				  occurrence.isWritable, occurrence.locationPath != nil else { return [] }
			let supported = SBJStructuralCollectionMutation.supportedOperations(for: occurrence.value)
			switch declaration.kind {
			case .array: return supported.intersection([.remove, .clear, .insert, .move])
			case .set, .dictionary: return supported.intersection([.remove, .clear])
			case .optional: return supported.intersection([.clearOptional])
			default: return []
			}
		}
	}

	struct Child {
		let key: String
		let declaration: SBJStructuralSemanticDeclaration
		let occurrence: SBJStructuralSemanticOccurrence?
		let enumCase: SBJStructuralSemanticCase?

		var isCollectionMember: Bool {
			guard enumCase == nil else { return false }
			switch declaration.path.last {
			case .member?, .dictionaryValue?: return true
			default: return false
			}
		}
	}

	struct Children {
		let entries: [Child]
		let complete: Bool
		/// Why a missing child cannot currently be reached, if known.
		fileprivate let unavailable: SBJPathFailure.Reason?
		fileprivate let inactiveKeys: [String]
	}

	private let catalog: SBJStructuralSemanticCatalog
	private let source: Source
	private let limit: Int
	private let declarations: [SBJDeclarationPath: SBJStructuralSemanticDeclaration]
	private let immediate: [SBJDeclarationPath: [SBJStructuralSemanticDeclaration]]

	public init(
		catalog: SBJStructuralSemanticCatalog,
		source: Source,
		limit: Int
	) {
		self.catalog = catalog
		self.source = source
		self.limit = max(0, limit)
		declarations = Dictionary(uniqueKeysWithValues: catalog.declarations.map { ($0.path, $0) })
		immediate = Dictionary(grouping: catalog.declarations.filter { !$0.path.isEmpty }, by: { Array($0.path.dropLast()) })
	}

	/// Interpret each literal key at its immediate parent. A partial path, a
	/// title with different capitalization or an alias is not an exact address.
	public func locate(_ path: SBJResolvedKeyPath) throws(SBJPathFailure.Reason) -> Node {
		try locate(path, materializeTerminal: true)
	}

	func root() throws(SBJPathFailure.Reason) -> Node {
		guard limit > 0 else { throw .resourceLimit }
		guard let root = declarations[[]] else { throw catalog.branchTruncated ? .resourceLimit : .invalidPath }
		return Node(declaration: root, occurrence: try occurrence(for: root, under: nil), enumCase: nil)
	}

	private func locate(_ path: SBJResolvedKeyPath, materializeTerminal: Bool) throws(SBJPathFailure.Reason) -> Node {
		var current = try root()
		for (index, component) in path.components.enumerated() {
			guard case .key(let key) = component else {
				current = try locateMember(of: current, member: component)
				continue
			}
			let children = try children(of: current)
			let matches = children.entries.filter { $0.key == key }
			guard matches.count <= 1 else { throw .ambiguousPath }
			// A partial enumeration cannot establish uniqueness, even if one
			// disclosed name happens to match the requested key.
			guard children.complete else { throw children.unavailable ?? .resourceLimit }
			guard let selected = matches.first else {
				if children.inactiveKeys.contains(key) { throw .runtimeState(.inactive) }
				throw children.unavailable ?? .invalidPath
			}
			if !materializeTerminal && index == path.components.count - 1 {
				current = try descendForNavigation(to: selected, from: current)
			} else {
				current = try descend(to: selected, from: current)
			}
		}
		return current
	}

	/// Select an immediate member by literal title or one-based ordinal.
	/// Ordinal selection is only defined for arrays, never sets or dictionaries.
	/// The result is snapshot evidence, not a reusable mutation location.
	public func locateMember(of path: SBJResolvedKeyPath, member: SBJSemanticMemberReference) throws(SBJPathFailure.Reason) -> Node {
		let parent = try locate(path)
		return try locateMember(of: parent, member: member)
	}

	func locateMember(of parent: Node, member: SBJSemanticMemberReference) throws(SBJPathFailure.Reason) -> Node {
		guard parent.enumCase == nil, parent.occurrence != nil else { throw .unsupportedOperation }
		switch parent.declaration.kind {
		case .array, .set, .dictionary: break
		default: throw .unsupportedOperation
		}
		let children = try children(of: parent)
		guard children.complete else { throw children.unavailable ?? .resourceLimit }
		let selected: Child
		switch member {
		case .key(let key):
			let matches = children.entries.filter { $0.key == key }
			guard matches.count <= 1 else { throw .ambiguousPath }
			guard let match = matches.first else { throw .invalidPath }
			selected = match
		case .ordinal(let ordinal):
			guard parent.declaration.kind == .array else { throw .unsupportedOperation }
			guard ordinal > 0, ordinal <= children.entries.count else { throw .invalidPath }
			selected = children.entries[ordinal - 1]
		}
		return try descend(to: selected, from: parent)
	}

	/// Materialize a selected immediate child only. Declaration children do not
	/// evaluate sibling properties; collection entries already carry occurrences.
	func descend(to child: Child, from parent: Node) throws(SBJPathFailure.Reason) -> Node {
		let value: SBJStructuralSemanticOccurrence?
		if let existing = child.occurrence { value = existing }
		else { value = try occurrence(for: child.declaration, under: parent.occurrence) }
		return .init(declaration: child.declaration, occurrence: value, enumCase: child.enumCase)
	}

	/// Resolving and describing a terminal declaration do not need its value.
	/// In particular, do not evaluate unrelated computed leaf getters while
	/// searching a live document. Container/enum/optional traversal may need
	/// the selected runtime value to establish the actual child keys.
	func descendForNavigation(to child: Child, from parent: Node) throws(SBJPathFailure.Reason) -> Node {
		if child.enumCase == nil && (child.declaration.kind == .leaf ||
			(child.declaration.kind == .optional && !child.declaration.hasChildren && child.declaration.isAtomic)) {
			return .init(declaration: child.declaration, occurrence: child.occurrence, enumCase: nil)
		}
		return try descend(to: child, from: parent)
	}

	/// Enumerate one structural level. The optional wrapper and dictionary's
	/// virtual value slot do not introduce semantic keys. Active enum case
	/// names do, preserving the case ownership of associated values.
	func children(of node: Node) throws(SBJPathFailure.Reason) -> Children {
		var node = node
		// An optional scalar has presence and a value, but no semantic
		// possessions. Describing it need not evaluate its getter.
		if node.declaration.kind == .optional && !node.hasChildren {
			return listed([], complete: true, unavailable: nil, inactive: [])
		}
		while node.enumCase == nil && node.declaration.kind == .optional {
			guard !node.declaration.truncated else { return listed([], complete: false, unavailable: .resourceLimit, inactive: []) }
			if let occurrence = node.occurrence, SBJStructuralType.optionalPresence(of: occurrence.value) == .notSet {
				return listed([], complete: true, unavailable: .runtimeState(.unset), inactive: [])
			}
			guard let wrapped = declarations[node.declaration.path + [.optionalMember]] else { throw .invalidPath }
			node = .init(declaration: wrapped, occurrence: try occurrence(for: wrapped, under: node.occurrence), enumCase: nil)
		}

		let declaration = node.declaration
		guard !declaration.truncated else { return listed([], complete: false, unavailable: .resourceLimit, inactive: []) }
		if let enumCase = node.enumCase {
			let payloads = (immediate[declaration.path] ?? []).filter {
				if case .enumPayload(let name, _)? = $0.path.last { return name == enumCase.sourceName }
				return false
			}
			return listed(payloads.map(declaredChild), complete: true, unavailable: nil, inactive: [])
		}
		switch declaration.kind {
		case .structure:
			return listed((immediate[declaration.path] ?? []).filter {
				if case .property? = $0.path.last { return true }; return false
			}.map(declaredChild), complete: true, unavailable: nil, inactive: [])
		case .enumeration:
			var cases = declaration.cases
			var inactive: [String] = []
			if let occurrence = node.occurrence {
				guard let value = occurrence.value as? any SBJEnumCaseIdentifiable else { throw .runtimeState(.missing) }
				inactive = cases.filter { $0.sourceName != value.sbjCaseName }.map(\.primaryName)
				cases = cases.filter { $0.sourceName == value.sbjCaseName }
				guard !cases.isEmpty else { throw .runtimeState(.missing) }
			}
			return listed(cases.map {
				.init(key: $0.primaryName, declaration: declaration, occurrence: node.occurrence, enumCase: $0)
			}, complete: true, unavailable: nil, inactive: inactive)
		case .array, .set, .dictionary:
			guard case .snapshot = source else { return listed([], complete: false, unavailable: .unavailable, inactive: []) }
			let path = declaration.path + (declaration.kind == .dictionary ? [.member, .dictionaryValue] : [.member])
			guard let element = declarations[path] else { throw .invalidPath }
			let result = try occurrences(for: element, under: node.occurrence)
			var entries: [Child] = []
			for occurrence in result.occurrences {
				guard let member = occurrence.members.last(where: { $0.declarationPath.last == .member }) else { throw .runtimeState(.missing) }
				// Use SBJStructure's semantic collection title verbatim. No
				// invented ordinal, identifier, alternate key or wildcard.
				entries.append(.init(key: member.title, declaration: element, occurrence: occurrence, enumCase: nil))
			}
			return listed(entries, complete: !result.truncated, unavailable: nil, inactive: [])
		case .leaf, .optional:
			return listed([], complete: true, unavailable: nil, inactive: [])
		}
	}

	public func describe(_ path: SBJResolvedKeyPath) throws(SBJPathFailure.Reason) -> SBJPathDescription {
		try describe(path, includeMethods: false, includingMethods: { _ in false })
	}

	/// Select declared method metadata without materializing the terminal value.
	/// The caller selects the capabilities to disclose; execution must revalidate.
	public func describe(_ path: SBJResolvedKeyPath,
						 includingMethods: (SBJStructuralSemanticMethod) -> Bool) throws(SBJPathFailure.Reason) -> SBJPathDescription {
		try describe(path, includeMethods: true, includingMethods: includingMethods)
	}

	private func describe(_ path: SBJResolvedKeyPath, includeMethods: Bool,
						  includingMethods: (SBJStructuralSemanticMethod) -> Bool) throws(SBJPathFailure.Reason) -> SBJPathDescription {
		let node = try locate(path, materializeTerminal: false)
		let children = try children(of: node)
		let info = node.enumCase?.nomenclature ?? (node.enumCase == nil ? node.declaration.nomenclature : nil)
		let title: String
		if case .key(let key)? = path.components.last { title = key }
		else { title = node.occurrence?.members.last?.title ?? node.declaration.primaryName }
		let nomenclature = SBJNomenclature(title: title, semanticType: info?.semanticType, summary: info?.summary, details: info?.details,
			aliases: info?.aliases ?? [], symbol: info?.symbol, accessibilityLabel: info?.accessibilityLabel,
			accessibilityHint: info?.accessibilityHint)
		// Preserve duplicate occurrences: the same key can be present twice,
		// but selecting it must fail rather than choose a member arbitrarily.
		let methods = includeMethods && node.enumCase == nil ? catalog.methods(at: node.declaration.path) : []
		// Never disclose a signature which cannot select one exact overload.
		let descriptions = methods.map { SBJPathMethodDescription($0) }
		let counts = Dictionary(grouping: descriptions, by: \.signature).mapValues(\.count)
		let disclosed: [SBJPathMethodDescription] = zip(methods, descriptions).compactMap { method, description in
			includingMethods(method) && counts[description.signature] == 1 ? description : nil
		}
		return .init(path: path, nomenclature: nomenclature, children: children.entries.map(\.key),
					 complete: children.complete, methods: disclosed,
					 hasValue: node.hasValue,
					 hasChildren: node.hasChildren,
					 valueTypeName: node.enumCase == nil ? node.declaration.logicalValueType.map { String(describing: $0) } : nil,
					 valueFormat: node.enumCase == nil ? node.declaration.valueFormat : nil,
					 isAtomic: node.enumCase == nil && node.declaration.isAtomic)
	}

	var projectionTraversalOptions: SBJTraversalOptions { catalog.options }

	/// Derive only addresses that strict navigation can select in this snapshot.
	func projectionComponent(for child: Child, index: Int, siblings: Children, parent: Node) -> SBJSemanticMemberReference? {
		guard siblings.complete else { return nil }
		if parent.declaration.kind == .array, parent.enumCase == nil, parent.occurrence != nil {
			return .ordinal(index + 1)
		}
		guard siblings.entries.filter({ $0.key == child.key }).count == 1 else { return nil }
		return .key(child.key)
	}

	private func declaredChild(_ declaration: SBJStructuralSemanticDeclaration) -> Child {
		.init(key: declaration.primaryName, declaration: declaration, occurrence: nil, enumCase: nil)
	}

	private func listed(
		_ entries: [Child],
		complete: Bool,
		unavailable: SBJPathFailure.Reason?,
		inactive: [String]
	) -> Children {
		.init(entries: Array(entries.prefix(limit)), complete: complete && entries.count <= limit,
			  unavailable: unavailable, inactiveKeys: inactive)
	}

	private func occurrence(for declaration: SBJStructuralSemanticDeclaration, under parent: SBJStructuralSemanticOccurrence?) throws(SBJPathFailure.Reason) -> SBJStructuralSemanticOccurrence? {
		guard case .snapshot = source else { return nil }
		let result = try occurrences(for: declaration, under: parent)
		guard !result.truncated else { throw .resourceLimit }
		guard result.occurrences.count <= 1 else { throw .ambiguousPath }
		guard let value = result.occurrences.first else { throw .runtimeState(.missing) }
		return value
	}

	private func occurrences(for declaration: SBJStructuralSemanticDeclaration, under parent: SBJStructuralSemanticOccurrence?) throws(SBJPathFailure.Reason) -> SBJStructuralSemanticResolution {
		guard case .snapshot(let root) = source, ObjectIdentifier(type(of: root)) == ObjectIdentifier(catalog.rootType) else { throw .unavailable }
		guard limit > 0 else { throw .resourceLimit }
		// Reuse generated accessors, not reflection or a second value walker.
		// Constrain every selected ancestor member by BOTH identity and
		// location in this snapshot. A dependent branch cannot leak members
		// from a different owner. Optional layers introduce no member key.
		let selected = parent?.members.filter { $0.declarationPath.last == .member } ?? []
		let result = catalog.resolve(in: root, path: declaration.path, limit: limit) { member in
			guard let ancestor = selected.first(where: { $0.declarationPath == member.declarationPath }) else { return true }
			return ancestor.identity == member.identity && ancestor.location == member.location
		}
		return result
	}
}
