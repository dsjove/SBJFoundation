import XCTest
@testable import SBJStructure

final class SBJOrderedStructuralTraversalTests: XCTestCase {
	// Test the source-independent walker directly. The intentionally
	// nonalphabetical siblings protect the caller's child enumeration order.
	private let tree = [
		"root": ["B", "A"], "B": ["B1", "B2"], "A": ["A1"]
	]

	func testTraversalOrderAndNodeLimitPreserveTheSamePrefix() {
		let cases: [(SBJTraversalOrder, [String])] = [
			(.ownershipFirst, ["root", "B", "B1", "B2", "A", "A1"]),
			(.siblingFirst, ["root", "B", "A", "B1", "B2", "A1"]),
		]
		for (order, expected) in cases {
			// Include a negative budget, every truncated prefix, exact
			// exhaustion on the boundary and surplus capacity.
			for maximumNodes in -1...(expected.count + 1) {
				var visited: [String] = []
				let result = SBJStructuralTraversal.traverse(
					from: "root", order: order, maximumNodes: maximumNodes
				) { node in
					visited.append(node)
					return .children(tree[node] ?? [], complete: true)
				}
				let count = max(0, maximumNodes)
				let complete = count >= expected.count
				XCTAssertEqual(visited, Array(expected.prefix(count)), "\(order), limit \(maximumNodes)")
				XCTAssertEqual(result.visitedNodes, visited.count)
				XCTAssertEqual(result.termination, complete ? .exhausted : .nodeLimitReached)
				XCTAssertTrue(result.enumerationsComplete)
				XCTAssertEqual(result.complete, complete)
			}
		}
	}

	func testIncompleteChildEnumerationRetainsObservedWork() {
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			var visited: [String] = []
			let result = SBJStructuralTraversal.traverse(from: "root", order: order, maximumNodes: 16) { node in
				visited.append(node)
				return .children(tree[node] ?? [], complete: node != "B")
			}
			XCTAssertEqual(visited.count, 6)
			XCTAssertTrue(visited.contains("B2"))
			XCTAssertTrue(visited.contains("A1"))
			XCTAssertEqual(result.termination, .exhausted)
			XCTAssertFalse(result.enumerationsComplete)
			XCTAssertFalse(result.complete)
		}
	}

	func testExplicitStopDoesNotVisitScheduledSiblingsOrChildren() {
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			var visited: [String] = []
			let result = SBJStructuralTraversal.traverse(from: "root", order: order, maximumNodes: 16) { node in
				visited.append(node)
				if node == "B" { return .stop }
				return .children(tree[node] ?? [], complete: true)
			}
			XCTAssertEqual(visited, ["root", "B"])
			XCTAssertEqual(result.visitedNodes, 2)
			XCTAssertEqual(result.termination, .visitorStopped)
			XCTAssertFalse(result.complete)
		}
	}

	func testVisitorErrorIsPropagatedWithoutVisitingMoreWork() {
		enum Failure: Error, Equatable { case unavailable }
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			var visited: [String] = []
			XCTAssertThrowsError(try SBJStructuralTraversal.traverse(from: "root", order: order, maximumNodes: 16) { node in
				visited.append(node)
				if node == "B" { throw Failure.unavailable }
				return .children(tree[node] ?? [], complete: true)
			}) { error in
				XCTAssertEqual(error as? Failure, .unavailable)
			}
			XCTAssertEqual(visited, ["root", "B"])
		}
	}

	func testSharedReferencesAreNotGloballyDeduplicatedAndCyclesAreBounded() {
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			var sharedCount = 0
			let result = SBJStructuralTraversal.traverse(from: "root", order: order, maximumNodes: 10) { node in
				switch node {
				case "root": return .children(["A", "B"], complete: true)
				case "A", "B": return .children(["shared"], complete: true)
				default:
					sharedCount += 1
					return .children([], complete: true)
				}
			}
			XCTAssertEqual(sharedCount, 2)
			XCTAssertEqual(result.visitedNodes, 5)
			XCTAssertTrue(result.complete)

			let cyclic = SBJStructuralTraversal.traverse(from: "loop", order: order, maximumNodes: 32) { node in
				.children([node], complete: true)
			}
			XCTAssertEqual(cyclic.visitedNodes, 32)
			XCTAssertEqual(cyclic.termination, .nodeLimitReached)
			XCTAssertFalse(cyclic.complete)
		}
	}

	#if DEBUG
	func testReachableTypeTraversalUsesSharedOrderingAndPreservesDefault() {
		let root = SBJStructureSampleEdgeModel.self
		let options = SBJTraversalOptions.definition
		let owned = SBJStructuralTraversal.reachableTypes(from: root, options: options, order: .ownershipFirst)
		let sibling = SBJStructuralTraversal.reachableTypes(from: root, options: options, order: .siblingFirst)
		let defaultOrder = SBJStructuralTraversal.reachableTypes(from: root, options: options)
		func identities(_ types: [Any.Type]) -> [ObjectIdentifier] { types.map { ObjectIdentifier($0) } }
		XCTAssertEqual(identities(defaultOrder), identities(owned))
		XCTAssertEqual(Set(identities(owned)), Set(identities(sibling)))
		XCTAssertEqual(sibling.count, Set(identities(sibling)).count)
		var seen: Set<ObjectIdentifier> = []
		let immediate = ([root as Any.Type] + SBJStructuralTraversal.childTypes(of: root, options: options))
			.filter { seen.insert(ObjectIdentifier($0)).inserted }
		XCTAssertEqual(identities(Array(sibling.prefix(immediate.count))), identities(immediate))

		var visited: [Any.Type] = []
		SBJStructuralTraversal.visitTypes(from: root, options: options, order: .siblingFirst) { visited.append($0) }
		XCTAssertEqual(identities(visited), identities(sibling))
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let recursive = SBJStructureSampleRecursiveChoice.self
			let types = SBJStructuralTraversal.reachableTypes(from: recursive, options: options, order: order)
			XCTAssertEqual(identities(types), [ObjectIdentifier(recursive)])
		}
	}
	#endif
}
