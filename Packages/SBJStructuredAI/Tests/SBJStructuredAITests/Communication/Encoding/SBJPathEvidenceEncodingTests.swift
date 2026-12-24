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
		#expect(fields["multipleAddressChoices"] == .boolean(true))
		#expect(first["matchKind"] == .string("allKeysMatched"))
		#expect(first["complete"] == .boolean(true))
		#expect(first["unmatchedKeys"] == .array([]))

	}
    @Test func resolutionStatusDistinguishesAddressFromMatch() throws {
        let a = try SBJResolutionCandidate(path: [.key("A")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
        let b = try SBJResolutionCandidate(path: [.key("B")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
        let partial = try SBJResolutionCandidate(path: [.key("A")], weight: 0.5, unmatchedKeys: ["Other"], resolved: true, complete: true)
        for (candidates, complete, expected) in [([a], true, "singleObservedMatchingAddress"), ([a,b], true, "multipleAddressChoices"), ([partial], true, "partialMatchesOnly"), ([a], false, "singleObservedMatchingAddress")] {
            let response = SBJPathResponse.resolve(.init(candidates: candidates, unrecognizedKeys: [], searchComplete: complete))
            guard case .object(let fields) = response.encodingNode else { throw SBJAIError.unexpectedModelOutput }
            #expect(fields["status"] == .string(expected))
            #expect(fields["searchComplete"] == .boolean(complete))
            #expect(fields["expansionsComplete"] == .boolean(true))
        }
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
