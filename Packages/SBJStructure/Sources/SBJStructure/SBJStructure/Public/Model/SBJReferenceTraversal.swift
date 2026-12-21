import Foundation

/// Synchronous structural operations track the active reference path, not all
/// previously visited objects. A shared child can therefore occur at more than
/// one legitimate structural address. No reference identities are persisted.
public enum SBJReferenceTraversal {
	public enum Operation: Hashable {
		case content, emptyContent, validation, resources, descendants, source
	}

	private struct Visit: Hashable {
		let operation: Operation
		let identity: ObjectIdentifier
	}

	private struct Pair: Hashable {
		let left: ObjectIdentifier
		let right: ObjectIdentifier
	}

	private final class ActivePath: NSObject {
		var visits: Set<Visit> = []
		var comparisons: Set<Pair> = []
	}

	private static let key = "SBJStructure.referenceTraversal"

	private static func withPath<Result>(_ body: (ActivePath) throws -> Result) rethrows -> Result {
		let dictionary = Thread.current.threadDictionary
		if let path = dictionary[key] as? ActivePath {
			return try body(path)
		}
		let path = ActivePath()
		dictionary[key] = path
		defer { dictionary.removeObject(forKey: key) }
		return try body(path)
	}

	/// Repeated references on the active path form a back edge. The caller
	/// determines the result for that edge according to its operation's contract.
	public static func visit<Result>(
		_ root: Any,
		operation: Operation,
		onCycle: @autoclosure () -> Result,
		_ body: () throws -> Result
	) rethrows -> Result {
		guard Swift.type(of: root) is AnyObject.Type else { return try body() }
		let visit = Visit(operation: operation, identity: ObjectIdentifier(root as AnyObject))
		return try withPath { path in
			guard path.visits.insert(visit).inserted else { return onCycle() }
			defer { path.visits.remove(visit) }
			return try body()
		}
	}

	/// Structural comparison follows pairs rather than individual identities.
	/// A repeated pair contributes no new structural difference. This compares
	/// content, not whether both graphs have equivalent sharing topology.
	public static func compare(
		_ lhs: AnyObject,
		_ rhs: AnyObject,
		_ body: () -> Bool
	) -> Bool {
		let pair = Pair(left: ObjectIdentifier(lhs), right: ObjectIdentifier(rhs))
		return withPath { path in
			guard path.comparisons.insert(pair).inserted else { return true }
			defer { path.comparisons.remove(pair) }
			return body()
		}
	}
}
