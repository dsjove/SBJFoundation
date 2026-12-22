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
		#expect(first["matchKind"] == .string("allKeysMatched"))
		#expect(first["complete"] == .boolean(true))
		#expect(first["unmatchedKeys"] == .array([]))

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
