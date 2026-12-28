import SBJStructure

/// Requested information, independent of the occurrence's atomicity.
public struct SBJSemanticProjectionOptions: OptionSet, Sendable {
	public let rawValue: Int
	public init(rawValue: Int) { self.rawValue = rawValue }
	public static let summary = Self(rawValue: 1 << 0)
	public static let value = Self(rawValue: 1 << 1)
	public static let possessions = Self(rawValue: 1 << 2)
	public static let capabilities = Self(rawValue: 1 << 3)
	public static let overview: Self = [.summary, .possessions]
}

public enum SBJSemanticProjectedValue: Sendable, Equatable {
	case notRequested, notApplicable, unavailable, value(SBJSchemaValue)
}

/// A selected occurrence or declaration. Addresses are snapshot claims, not authorization.
public struct SBJSemanticProjection: Sendable {
	public let name: String
	public let address: SBJResolvedKeyPath?
	public let declaration: SBJStructuralSemanticDeclaration
	public let enumCase: SBJStructuralSemanticCase?
	public let summary: String?
	public let value: SBJSemanticProjectedValue
	public let runtimeState: SBJRuntimeState?
	public let possessions: [SBJSemanticProjection]?
	public let possessionsComplete: Bool?
	public let supportedOwnershipOperations: Set<SBJCollectionOperationKind>?
	public var isAtomic: Bool { enumCase == nil && declaration.isAtomic }
	public var hasValue: Bool { enumCase == nil && declaration.hasValue }
	public var hasChildren: Bool {
		enumCase?.hasChildren ?? declaration.hasChildren
	}
	public var valueType: Any.Type? { enumCase == nil ? declaration.logicalValueType : nil }
}

public extension SBJPathNavigation {
	/// Project a selected node and, when requested, bounded semantic descendants.
	/// A depth of zero does not enumerate possessions. Descendants normally
	/// inherit the requested information; an empty descendant selection
	/// retrieves names and addresses without materializing their values.
	func project(
		_ path: SBJResolvedKeyPath,
		information: SBJSemanticProjectionOptions = .overview,
		maximumDepth: Int = 1,
		descendantInformation: SBJSemanticProjectionOptions? = nil,
		budget: inout SBJRuntimeEvidenceBudget
	) throws -> SBJSemanticProjection {
		let node = try locate(path)
		let name: String
		if case .key(let key)? = path.components.last { name = key }
		else { name = node.occurrence?.members.last?.title ?? node.declaration.primaryName }
		return try projectNode(node, name: name, address: path, information: information,
			descendantInformation: descendantInformation, depth: max(0, min(64, maximumDepth)), budget: &budget)
	}

	private func projectNode(_ node: Node, name: String, address: SBJResolvedKeyPath?,
		information: SBJSemanticProjectionOptions, descendantInformation: SBJSemanticProjectionOptions?,
		depth: Int, budget: inout SBJRuntimeEvidenceBudget) throws -> SBJSemanticProjection {
		let overlayRead = try node.occurrence.flatMap { occurrence in
            try semanticOverlayRead(occurrence.value, enabled: node.declaration.propertyOverlay != nil && !information.intersection([.summary, .value]).isEmpty)
        }
        let summary: String?
        if information.contains(.summary), node.enumCase == nil {
            summary = overlayRead.map { semanticOverlaySummary($0) } ?? node.occurrence.map { SBJStructuralSummary.summary(of: $0.value) }
        } else { summary = nil }
		guard budget.consume(nodes: 1, bytes: name.utf8.count + (summary?.utf8.count ?? 0)) else {
			throw SBJSemanticValueError.resourceLimit
		}
		let value: SBJSemanticProjectedValue
		if !information.contains(.value) { value = .notRequested }
		else if node.enumCase != nil || !node.declaration.hasValue { value = .notApplicable }
		else if let overlayRead {
            if case .value(let raw) = overlayRead,
               let projected = try SBJSchemaValue.readBounded(raw, options: projectionTraversalOptions, budget: &budget) {
                value = .value(projected)
            } else { value = .unavailable }
        }
        else if node.enumCase == nil, let occurrence = node.occurrence,
			let projected = try SBJSchemaValue.readBounded(occurrence.value, options: projectionTraversalOptions, budget: &budget) {
			value = .value(projected)
		} else { value = .unavailable }
		// An absent non-value owner is distinct from an existing empty owner.
		let runtimeState: SBJRuntimeState?
		if value == .notApplicable, node.declaration.kind == .optional, let occurrence = node.occurrence,
		   SBJStructuralType.optionalPresence(of: occurrence.value) == .notSet {
			runtimeState = .unset
		} else { runtimeState = nil }
		var possessions: [SBJSemanticProjection]? = nil
		var complete: Bool? = nil
		if information.contains(.possessions), depth > 0 {
			let children = try children(of: node)
			complete = children.complete
			possessions = []
			for (index, child) in children.entries.enumerated() {
				let component = projectionComponent(for: child, index: index, siblings: children, parent: node)
				let childAddress = address.flatMap { parent in component.map { SBJResolvedKeyPath(components: parent.components + [$0]) } }
				let childInformation = descendantInformation ?? information
				let selected: Node
				if childInformation.isEmpty {
					selected = .init(declaration: child.declaration, occurrence: nil, enumCase: child.enumCase)
				} else {
					selected = try descend(to: child, from: node)
				}
				possessions?.append(try projectNode(selected, name: child.key, address: childAddress,
					information: childInformation, descendantInformation: descendantInformation,
					depth: depth - 1, budget: &budget))
			}
		}
		return .init(name: name, address: address, declaration: node.declaration, enumCase: node.enumCase,
			summary: summary, value: value, runtimeState: runtimeState, possessions: possessions, possessionsComplete: complete,
			supportedOwnershipOperations: information.contains(.capabilities) ? node.supportedOwnershipOperations : nil)
	}
}

// Optional owner absence is distinct from unavailable feedback on a present owner.
func semanticOverlayRead(_ value: Any, enabled: Bool) throws -> SBJPropertyOverlayRead? {
    guard enabled else { return nil }
    if let overlay = value as? any SBJStructuralPropertyOverlay { return try overlay.readOverlay() }
    if case .optional? = SBJStructuralType.container(of: Swift.type(of: value)),
       let container = value as? any SBJStructuralValueContainer,
       let child = container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).first {
        return try semanticOverlayRead(child.value, enabled: true)
    }
    return nil
}

func semanticOverlaySummary(_ read: SBJPropertyOverlayRead) -> String {
    switch read {
    case .unavailable: return "Unavailable"
    case .value(let value): return SBJStructuralSummary.summary(of: value)
    }
}
