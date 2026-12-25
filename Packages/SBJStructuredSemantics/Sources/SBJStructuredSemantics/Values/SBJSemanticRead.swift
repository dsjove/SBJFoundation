import SBJStructure

/// Interaction scope is independent of the presentation of a declaration.
public enum SBJSemanticReadScope: Sendable, Equatable {
	case atomic
	case structural
}

/// A possession summary is not a substitute for its authoritative value.
public struct SBJSemanticPossessionSummary: Sendable, Equatable {
	public let name: String
	public let relativePath: SBJResolvedKeyPath?
	public let summary: String
}

public struct SBJSemanticReadEvidence: Sendable, Equatable {
	public let summary: String
	public let value: SBJSchemaValue?
	public let possessions: [String: String]
	public let unprojectedFields: [String: String]
	public let collectionCount: Int?
	public let isAtomic: Bool
	public let memberSummaries: [SBJSemanticPossessionSummary]

	public var projectionUnavailable: Bool { isAtomic && value == nil }

	init(summary: String, value: SBJSchemaValue?, possessions: [String: String], unprojectedFields: [String: String], collectionCount: Int?, isAtomic: Bool = false, memberSummaries: [SBJSemanticPossessionSummary] = []) {
		self.summary = summary; self.value = value; self.possessions = possessions
		self.unprojectedFields = unprojectedFields; self.collectionCount = collectionCount
		self.isAtomic = isAtomic; self.memberSummaries = memberSummaries
	}
}

public extension SBJStructuralSemanticOccurrence {
	/// Read one selected occurrence. Atomic scope includes immediate atomic
	/// fields and summaries of other possessions, not their recursive values.
	func read(declaration: SBJStructuralSemanticDeclaration, scope: SBJSemanticReadScope = .atomic,
			  options: SBJTraversalOptions = .all, budget: inout SBJRuntimeEvidenceBudget) throws -> SBJSemanticReadEvidence {
		if scope == .atomic, let overlay = try semanticOverlayRead(value, enabled: declaration.propertyOverlay != nil) {
            let summary = semanticOverlaySummary(overlay)
            guard budget.consume(nodes: 1, bytes: summary.utf8.count) else { throw SBJSemanticValueError.resourceLimit }
            let projected: SBJSchemaValue?
            switch overlay {
            case .unavailable: projected = nil
            case .value(let raw): projected = try SBJSchemaValue.readBounded(raw, options: options, budget: &budget)
            }
            return .init(summary: summary, value: projected, possessions: [:], unprojectedFields: [:], collectionCount: nil, isAtomic: true)
        }
        let summary = SBJStructuralSummary.summary(of: value)
		guard budget.consume(nodes: 1, bytes: summary.utf8.count) else { throw SBJSemanticValueError.resourceLimit }
		let count = semanticCollectionCount(value)
		if scope == .structural || declaration.isAtomic || declaration.kind == .leaf {
			return .init(summary: summary, value: try SBJSchemaValue.readBounded(value, options: options, budget: &budget), possessions: [:], unprojectedFields: [:], collectionCount: count, isAtomic: declaration.isAtomic || declaration.kind == .leaf)
		}
		return try scopedEvidence(value, summary: summary, hints: declaration.hints, options: options, budget: &budget)
	}
}

private func scopedEvidence(_ value: Any, summary: String, hints: [SBJPropertyHint], options: SBJTraversalOptions,
							budget: inout SBJRuntimeEvidenceBudget) throws -> SBJSemanticReadEvidence {
	let type = Swift.type(of: value)
	if case .optional? = SBJStructuralType.container(of: type), let container = value as? any SBJStructuralValueContainer {
		guard let child = container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).first else {
			return .init(summary: summary, value: .null, possessions: [:], unprojectedFields: [:], collectionCount: nil)
		}
		guard budget.consume(nodes: 1, bytes: 0) else { throw SBJSemanticValueError.resourceLimit }
		return try scopedEvidence(child.value, summary: summary, hints: hints, options: options, budget: &budget)
	}
	if let structure = value as? any SBJStructured {
		return try scopedStructure(structure, summary: summary, options: options, budget: &budget)
	}
	if let count = semanticCollectionCount(value), let container = value as? any SBJStructuralValueContainer {
		let children = container.sbjStructuralChildren(itemTitleKey: SBJStructuralCollectionKeys.title(in: hints), identityKeyPath: SBJStructuralCollectionKeys.identityKeyPath(in: hints))
		let ordered: Bool
		if case .array? = SBJStructuralType.container(of: type) { ordered = true } else { ordered = false }
		var frequencies: [String: Int] = [:]
		for child in children { frequencies[child.title, default: 0] += 1 }
		var members: [SBJSemanticPossessionSummary] = []
		for (index, child) in children.enumerated() {
			let description = SBJStructuralSummary.summary(of: child.value)
			guard budget.consume(nodes: 1, bytes: child.title.utf8.count + description.utf8.count) else { throw SBJSemanticValueError.resourceLimit }
			let path: SBJResolvedKeyPath? = ordered ? .init(components: [.ordinal(index + 1)]) : (!child.title.isEmpty && frequencies[child.title] == 1 ? .init(keys: [child.title]) : nil)
			members.append(.init(name: child.title, relativePath: path, summary: description))
		}
		return .init(summary: summary, value: nil, possessions: [:], unprojectedFields: [:], collectionCount: count, memberSummaries: members)
	}
	return .init(summary: summary, value: nil, possessions: [:], unprojectedFields: [:], collectionCount: nil)
}

private func scopedStructure<Value: SBJStructured>(_ value: Value, summary: String, options: SBJTraversalOptions,
												 budget: inout SBJRuntimeEvidenceBudget) throws -> SBJSemanticReadEvidence {
	var fields: [String: SBJSchemaValue] = [:]
	var possessions: [String: String] = [:]
	var unprojected: [String: String] = [:]
	var members: [SBJSemanticPossessionSummary] = []
	let properties = SBJStructuralTraversal.definition(of: Value.self, options: options)
	var frequencies: [String: Int] = [:]
	for property in properties { frequencies[property.primaryName, default: 0] += 1 }
	for property in properties {
		let child = property.metadata.value(in: value)
		let name = property.primaryName
		guard budget.consume(nodes: 1, bytes: name.utf8.count) else { throw SBJSemanticValueError.resourceLimit }
		let atomic = SBJStructuralType.isAtomic(property.valueType, override: SBJStructuralType.atomicityOverride(in: property.hints))
		if let overlay = try semanticOverlayRead(child, enabled: atomic) {
            if case .value(let raw) = overlay, let projected = try SBJSchemaValue.readBounded(raw, options: options, budget: &budget) {
                fields[name] = projected
            } else { unprojected[name] = semanticOverlaySummary(overlay) }
        } else if atomic, let projected = try SBJSchemaValue.readBounded(child, options: options, budget: &budget) {
			fields[name] = projected
		} else {
			let description = SBJStructuralSummary.summary(of: child)
			guard budget.consume(nodes: 0, bytes: description.utf8.count) else { throw SBJSemanticValueError.resourceLimit }
			if atomic { unprojected[name] = description } else {
				possessions[name] = description
				members.append(.init(name: name, relativePath: frequencies[name] == 1 ? .init(keys: [name]) : nil, summary: description))
			}
		}
	}
	return .init(summary: summary, value: .object(fields), possessions: possessions, unprojectedFields: unprojected, collectionCount: nil, memberSummaries: members)
}

private func semanticCollectionCount(_ value: Any) -> Int? {
	switch SBJStructuralType.container(of: Swift.type(of: value)) {
	case .array?, .set?, .dictionary?: return SBJStructuralType.collectionCount(of: value)
	default: return nil
	}
}
