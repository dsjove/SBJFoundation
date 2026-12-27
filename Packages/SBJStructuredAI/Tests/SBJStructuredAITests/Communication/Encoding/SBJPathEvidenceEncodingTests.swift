import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Ordered-path evidence transport")
struct SBJPathEvidenceEncodingTests {
	@Test func groupedResponsePreservesTypedAlternatives() throws {
		let candidate = try SBJResolutionCandidate(path: [.key("Items"), .alternatives(["0", "*", "null", "a/b~c"]), .key("Name")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		let response = SBJPathResponse.resolve(.init(candidates: [candidate], unrecognizedKeys: [], searchComplete: true))
		guard case .object(let fields) = response.encodingNode, case .array(let candidates)? = fields["candidates"],
			  case .object(let first)? = candidates.first else { throw SBJAIError.unexpectedModelOutput }
		#expect(first["path"] == .array([.object(["key": .string("Items")]), .object(["alternatives": .array(["0", "*", "null", "a/b~c"].map { .string($0) })]), .object(["key": .string("Name")])]))
		#expect(first["addressKind"] == .string("groupedAddresses"))
		#expect(fields["status"] == .string("fullMatch"))
		#expect(first["matchKind"] == nil)
		#expect(first["complete"] == .boolean(true))
		#expect(first["unmatchedKeys"] == nil)
	}

	@Test func resolutionStatusIsCoverageAndCompletenessNotAddressCount() throws {
		let a = try SBJResolutionCandidate(path: [.key("A")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		let b = try SBJResolutionCandidate(path: [.key("B")], weight: 0.8, unmatchedKeys: [], resolved: true, complete: true)
		let hint = try SBJResolutionCandidate(path: [.key("A")], weight: 1, unmatchedKeys: [], resolved: false, complete: true)
		let partial = try SBJResolutionCandidate(path: [.key("A")], weight: 0.5, unmatchedKeys: ["Other"], resolved: true, complete: true)
		let incomplete = try SBJResolutionCandidate(path: [.key("Items"), .alternatives(["A", "B"])], weight: 1, unmatchedKeys: [], resolved: true, complete: false)

		// One truth table for observed coverage and independent aggregate
		// completeness. Addressability and number of choices do not alter it.
		let cases: [([SBJResolutionCandidate], Bool, String, Bool)] = [
			([], true, "noMatch", true),
			([], false, "noMatch", false),
			([partial], true, "partialMatch", true),
			([partial], false, "partialMatch", false),
			([a], true, "fullMatch", true),
			([a, b], true, "fullMatch", true),
			([hint], true, "fullMatch", true),
			([a, hint], true, "fullMatch", true),
			([a], false, "fullMatch", false),
			([incomplete], true, "fullMatch", false),
			([incomplete], false, "fullMatch", false)
		]
		for (candidates, searchComplete, status, complete) in cases {
			let response = SBJPathResponse.resolve(.init(candidates: candidates, unrecognizedKeys: [], searchComplete: searchComplete))
			guard case .object(let fields) = response.encodingNode,
				  case .array(let encoded)? = fields["candidates"] else { throw SBJAIError.unexpectedModelOutput }
			#expect(Set(fields.keys) == Set(["status", "complete", "candidates", "unrecognizedKeys"]))
			#expect(fields["status"] == .string(status))
			#expect(fields["complete"] == .boolean(complete))
			#expect(encoded.count == candidates.count)
		}
	}

	@Test func twoFullMatchesDiscloseBothAddressesWithoutASelectionClaim() throws {
		let candidates = try ["A", "B"].map {
			try SBJResolutionCandidate(path: [.key($0), .key("Name")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		}
		let evidence = SBJPathResolutionEvidence(candidates: candidates, unrecognizedKeys: [], searchComplete: true)
		let expected: SBJEncodingNode = .object([
			"status": .string("fullMatch"),
			"complete": .boolean(true),
			"candidates": .array(["A", "B"].map { owner in
				.object([
					"path": .array([.object(["key": .string(owner)]), .object(["key": .string("Name")])]),
					"addressKind": .string("exactAddress"),
					"complete": .boolean(true)
				])
			}),
			"unrecognizedKeys": .array([])
		])
		#expect(SBJPathResponse.resolve(evidence).encodingNode == expected)
	}

	@Test func unavailableRuntimeBranchHasTypedFailureEvidence() throws {
		let path = SBJResolvedKeyPath(keys: ["Optional", "Name"])
		let response = SBJPathResponse.failure(.init(path: path, reason: .runtimeState(.unset)))
		let evidence = response.encodingNode.flow
		#expect(evidence.contains("runtimeState"))
		#expect(evidence.contains("unset"))
		#expect(!evidence.contains("declarationID"))
	}
}
