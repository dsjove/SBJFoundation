import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Ordered-path evidence transport")
struct SBJPathEvidenceEncodingTests {
    @Test func groupedResponseUsesExistingYAMLTransportAndBounds() throws {
        let candidate = try SBJResolutionCandidate(path: [.key("Items"), .alternatives(["0", "*", "null", "a/b~c"]), .key("Name")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
        let response = SBJPathResponse.resolve(.init(candidates: [candidate], unrecognizedKeys: [], searchComplete: true))
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: 10_000))
        let evidence = try encoder.encode(response)
        #expect(evidence.text.contains(#"["Items", ["0", "*", "null", "a/b~c"], "Name"]"#))
        #expect(!evidence.text.contains("declarationID"))
        #expect(!evidence.text.contains("referenceID"))
        let exact = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: evidence.utf8Bytes))
        #expect(try exact.encode(response).text == evidence.text)
        let small = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: evidence.utf8Bytes - 1))
        #expect(throws: SBJEncodingError.resourceLimit) { try small.encode(response) }
    }
    @Test func unavailableRuntimeBranchHasTypedFailureEvidence() throws {
        let path = SBJResolvedKeyPath(keys: ["Optional", "Name"])
        let response = SBJPathResponse.failure(.init(path: path, reason: .runtimeState(.unset)))
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: 10_000))
        let evidence = try encoder.encode(response).text
        #expect(evidence.contains("runtimeState"))
        #expect(evidence.contains("unset"))
        #expect(!evidence.contains("declarationID"))
    }
}
