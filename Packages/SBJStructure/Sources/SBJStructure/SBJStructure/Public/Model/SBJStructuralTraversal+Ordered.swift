/// Exploration order is independent of declaration visibility, atomicity,
/// matching, identity and presentation preferences.
public enum SBJTraversalOrder: Sendable, Equatable {
	/// Depth-first: visit an owner's descendants before the next sibling.
	case ownershipFirst
	/// Breadth-first: visit all nodes at a depth before deeper descendants.
	case siblingFirst
}

/// The supplied source enumerates immediate child references, in its own
/// canonical order. A visitor can stop explicitly or intentionally follow no
/// children. Incomplete enumeration is distinct from an intentional leaf.
public enum SBJTraversalStep<Node> {
	case children([Node], complete: Bool)
	case stop
}

public struct SBJTraversalResult: Sendable, Equatable {
	public enum Termination: Sendable, Equatable {
		case exhausted
		case nodeLimitReached
		case visitorStopped
	}

	/// Includes the root and every invocation of the visitor.
	public let visitedNodes: Int
	public let termination: Termination
	/// All immediate child enumerations supplied to the walker were complete.
	public let enumerationsComplete: Bool
	/// All eligible work supplied by the source was visited.
	public var complete: Bool { termination == .exhausted && enumerationsComplete }
}

public extension SBJStructuralTraversal {
	/// Synchronous, bounded traversal over an explicitly supplied root and
	/// immediate-child references. The source may defer materializing a
	/// reference until its visitor is invoked. No global identity deduplication,
	/// matching, independent child sorting or value access occurs here.
	///
	/// The pending frontier is bounded by the remaining visit budget.
	/// Callers supply their own child enumeration bounds and occurrence/identity
	/// policy. A nonpositive node budget visits nothing.
	static func traverse<Node>(
		from root: Node,
		order: SBJTraversalOrder,
		maximumNodes: Int,
		visit: (Node) throws -> SBJTraversalStep<Node>
	) rethrows -> SBJTraversalResult {
		guard maximumNodes > 0 else {
			return .init(visitedNodes: 0, termination: .nodeLimitReached, enumerationsComplete: true)
		}
		var pending = [root]
		var next = 0
		var visited = 0
		var omitted = false
		var enumerationsComplete = true

		while true {
			let node: Node
			switch order {
			case .ownershipFirst:
				guard let selected = pending.popLast() else {
					return .init(visitedNodes: visited, termination: omitted ? .nodeLimitReached : .exhausted,
								 enumerationsComplete: enumerationsComplete)
				}
				node = selected
			case .siblingFirst:
				guard next < pending.count else {
					return .init(visitedNodes: visited, termination: omitted ? .nodeLimitReached : .exhausted,
								 enumerationsComplete: enumerationsComplete)
				}
				node = pending[next]
				next += 1
			}
			visited += 1
			let children: [Node]
			switch try visit(node) {
			case .stop:
				return .init(visitedNodes: visited, termination: .visitorStopped, enumerationsComplete: enumerationsComplete)
			case .children(let values, let complete):
				children = values
				enumerationsComplete = enumerationsComplete && complete
			}

			let remaining = maximumNodes - visited
			switch order {
			case .ownershipFirst:
				// New children precede the existing stack. If the budget
				// cannot accommodate both, discard only its lowest-priority
				// (oldest) work, never a nearer descendant.
				let admitted = min(children.count, remaining)
				let retained = remaining - admitted
				if pending.count > retained {
					pending.removeFirst(pending.count - retained)
					omitted = true
				}
				if admitted < children.count { omitted = true }
				pending.append(contentsOf: children.prefix(admitted).reversed())
			case .siblingFirst:
				// Existing peers have priority over newly enumerated children.
				let available = remaining - (pending.count - next)
				let admitted = min(children.count, available)
				if admitted < children.count { omitted = true }
				pending.append(contentsOf: children.prefix(admitted))
			}
		}
	}
}
