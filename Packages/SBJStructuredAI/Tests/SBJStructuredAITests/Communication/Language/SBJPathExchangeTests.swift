import SBJStructuredSemantics
import Foundation
import SBJLocalization
import Testing
@testable import SBJStructuredAI

@Suite("Ordered-path actor language")
struct SBJPathExchangeTests {
	@Test func ordinalEvidenceDoesNotCollideWithLiteralKeyAndBatchHasOneOutcome() {
		let literal = SBJResolvedKeyPath(keys: ["Items", "[ordinal: 1]"])
		let ordinal = SBJResolvedKeyPath(components: [.key("Items"), .ordinal(1)])
		let left = SBJPathResponse.read(.init(path: literal, content: .value(.null)))
		let right = SBJPathResponse.read(.init(path: ordinal, content: .value(.null)))
		#expect(left.encodingNode != right.encodingNode)
		#expect(right.encodingNode == .object(["path": .array([.object(["key": .string("Items")]), .object(["ordinal": .number("1")])]), "value": .object(["kind": .string("null"), "value": .null])]))
		let request = SBJPathRequest.transform([.write(path: ordinal, value: .null), .remove(path: literal)])
		#expect(request.exactPaths == [ordinal, literal])
		#expect(request.exactPath == nil)
		#expect(SBJPathResponse.transform(.init(outcome: .committed)).encodingNode == .object(["status": .string("committed")]))
	}

	@Test func approximateKeysAndExactAddressesPreserveLiteralOccurrences() {
		let keys = ["name", "Owner", "name", "*"]
		#expect(SBJPathRequest.resolve(keys: keys) == .resolve(keys: keys))
		#expect(SBJPathRequest.resolve(keys: keys).exactPath == nil)
		let path = SBJResolvedKeyPath(keys: ["Owner", "0", "*", "a/b~c", "Name"])
		#expect(SBJPathRequest.describe(path: path).exactPath == path)
		#expect(SBJPathRequest.read(path: path).exactPath == path)
		#expect(SBJPathRequest.write(path: path, value: .unsigned(UInt64.max)).exactPath == path)
		#expect(SBJPathRequest.describe(path: .init(keys: [])).exactPath?.keys == [])
	}

	@Test func alternativesPreserveCommonPathWithoutCrossProduct() throws {
		let candidate = try SBJResolutionCandidate(path: [
			.key("Owners"), .branches([
				"A": [.key("Items"), .alternatives(["Red", "Blue"])],
				"B": [.key("Items"), .branches(["Green": [.key("Parts"), .alternatives(["X", "Y"]) ]])]
			]), .key("Weight")
		], weight: 0.8, unmatchedKeys: [], resolved: true, complete: true)
		#expect(candidate.containsResolvedPath(.init(keys: ["Owners", "A", "Items", "Red", "Weight"])))
		#expect(candidate.containsResolvedPath(.init(keys: ["Owners", "A", "Items", "Blue", "Weight"])))
		#expect(candidate.containsResolvedPath(.init(keys: ["Owners", "B", "Items", "Green", "Parts", "Y", "Weight"])))
		#expect(!candidate.containsResolvedPath(.init(keys: ["Owners", "B", "Items", "Red", "Weight"])))
		#expect(!candidate.containsResolvedPath(.init(keys: ["Owners", "A", "Items", "Green", "Parts", "Y", "Weight"])))
		#expect(!candidate.containsResolvedPath(.init(keys: ["Owners", "a", "Items", "Red", "Weight"])))
		#expect(!candidate.containsResolvedPath(.init(keys: ["Owners", "A", "Items", "Red"])))
		#expect(!candidate.containsResolvedPath(.init(keys: ["Owners", "A", "Items", "Red", "Weight", "Extra"])))
		let response = SBJPathResponse.resolve(.init(candidates: [candidate], unrecognizedKeys: [], searchComplete: true))
		let node = response.encodingNode
		guard case .object(let fields) = node, case .array(let candidates) = fields["candidates"],
			  case .object(let encoded) = try #require(candidates.first) else {
			Issue.record("Expected grouped response"); return
		}
		// The explicit discriminators keep branch evidence distinct from concrete
		// address components, while preserving ownership-dependent alternatives.
		let expectedPath: SBJEncodingNode = .array([
			.object(["key": .string("Owners")]),
			.object(["branches": .object([
				"A": .array([
					.object(["key": .string("Items")]),
					.object(["alternatives": .array([.string("Red"), .string("Blue")])])
				]),
				"B": .array([
					.object(["key": .string("Items")]),
					.object(["branches": .object([
						"Green": .array([
							.object(["key": .string("Parts")]),
							.object(["alternatives": .array([.string("X"), .string("Y")])])
						])
					])])
				])
			])]),
			.object(["key": .string("Weight")])
		])
		#expect(encoded["path"] == expectedPath)
		#expect(encoded["weight"] == nil)
		#expect(fields["multipleAddressChoices"] == .boolean(true))
		#expect(encoded["unmatchedKeys"] == .array([]))
		#expect(encoded["complete"] == .boolean(true))
		#expect(fields["complete"] == .boolean(true))
		#expect(fields["unrecognizedKeys"] == .array([]))
		#expect(node.flow.components(separatedBy: "\"Weight\"").count == 2)
	}

	@Test func invalidCandidateEvidenceIsRejected() {
		for weight in [-0.1, 1.1, Double.nan, Double.infinity] {
			#expect(throws: SBJResolutionContractError.invalidWeight) {
				try SBJResolutionCandidate(path: [.key("Name")], weight: weight, unmatchedKeys: [], resolved: true, complete: true)
			}
		}
		for path: [SBJResolutionComponent] in [[.alternatives([])], [.alternatives(["A", "A"])], [.branches([:])], [.branches(["A": [.alternatives([])]])]] {
			#expect(throws: SBJResolutionContractError.invalidPathAlternatives) {
				try SBJResolutionCandidate(path: path, weight: 0.5, unmatchedKeys: [], resolved: true, complete: true)
			}
		}
	}

	@Test func incompleteExpansionIsDistinctFromAddressValidityAndUnrecognizedKeys() throws {
		let concrete = try SBJResolutionCandidate(path: [.key("Items"), .alternatives(["A", "B"]), .key("Name")], weight: 0.6,
												  unmatchedKeys: ["Unknown", "Unknown"], resolved: true, complete: false)
		let partial = try SBJResolutionCandidate(path: [.key("Items")], weight: 0.4, unmatchedKeys: ["Name"], resolved: false, complete: false)
		let result = SBJResolutionResult(candidates: [concrete, partial], unrecognizedKeys: ["Unknown", "Unknown"], searchComplete: true)
		#expect(!result.complete)
		#expect(concrete.containsResolvedPath(.init(keys: ["Items", "A", "Name"])))
		#expect(!partial.containsResolvedPath(.init(keys: ["Items"])))
		let encoded = SBJPathResponse.resolve(.init(result)).encodingNode
		guard case .object(let fields) = encoded, case .array(let candidates) = fields["candidates"],
			  case .object(let first) = try #require(candidates.first) else { Issue.record("Expected candidates"); return }
		#expect(fields["complete"] == .boolean(false))
		#expect(fields["unrecognizedKeys"] == .array([.string("Unknown"), .string("Unknown")]))
		#expect(first["addressKind"] == .string("groupedAddresses"))
		#expect(first["matchKind"] == .string("partialMatch"))
		if case .object(let second) = candidates[1] {
			#expect(second["addressKind"] == .string("notAddressable"))
		} else { Issue.record("Expected second candidate") }
		#expect(first["complete"] == .boolean(false))
		#expect(first["unmatchedKeys"] == fields["unrecognizedKeys"])
		let noMatch = SBJPathResponse.resolve(.init(candidates: [], unrecognizedKeys: ["Unknown"], searchComplete: true))
		#expect(noMatch.encodingNode == .object(["candidates": .array([]), "status": .string("noMatch"), "complete": .boolean(true), "searchComplete": .boolean(true), "expansionsComplete": .boolean(true), "multipleAddressChoices": .boolean(false), "unrecognizedKeys": .array([.string("Unknown")])]))
		#expect(!SBJResolutionResult(candidates: [], unrecognizedKeys: [], searchComplete: false).complete)
		let root = try SBJResolutionCandidate(path: [], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		#expect(root.containsResolvedPath(.init(keys: [])))
		#expect(!root.containsResolvedPath(.init(keys: [""])))
	}

	@Test func describeDisclosesOnlyImmediateChildrenAndNomenclature() {
		let result = SBJPathDescription(path: .init(keys: ["Details"]), nomenclature: .init(title: "Details", summary: "Meaning", details: "More meaning", aliases: ["Info"], children: ["name": .init(title: "Name", details: "Not disclosed")]), children: ["Name", "0", "*"], complete: false)
		#expect(result.nomenclature.children.isEmpty)
		#expect(SBJPathResponse.describe(result).encodingNode == .object([
			"path": .array([.object(["key": .string("Details")])]),
			"nomenclature": .object(["title": .string("Details"), "summary": .string("Meaning"), "details": .string("More meaning"), "aliases": .array([.string("Info")])]),
			"members": .array(["Name", "0", "*"].map { .object(["name": .string($0), "addressKind": .string("notAddressable")]) }), "complete": .boolean(false)
		]))
	}

	@Test func descriptionAddressesOnlyUniqueCompleteMembers() {
		let result = SBJPathDescription(path: .init(keys: ["Items"]), nomenclature: .init(title: "Items"), children: ["A", "A", "0"], complete: true)
		guard case .object(let fields) = SBJPathResponse.describe(result).encodingNode else { Issue.record("Expected description"); return }
		let ambiguous: SBJEncodingNode = .object(["name": .string("A"), "addressKind": .string("notAddressable")])
		#expect(fields["members"] == .array([ambiguous, ambiguous, .object(["name": .string("0"), "path": .array([.object(["key": .string("Items")]), .object(["key": .string("0")])])])]))
	}

	@Test func readDistinguishesTypedNullFromAbsentState() {
		let path = SBJResolvedKeyPath(keys: ["Optional"])
		let null = SBJPathResponse.read(.init(path: path, content: .value(.null)))
		let unset = SBJPathResponse.read(.init(path: path, content: .state(.unset)))
		#expect(null.encodingNode == .object(["path": .array([.object(["key": .string("Optional")])]), "value": .object(["kind": .string("null"), "value": .null])]))
		#expect(unset.encodingNode == .object(["path": .array([.object(["key": .string("Optional")])]), "state": .string("unset")]))
		#expect(null != unset)
		let literal = SBJPathResponse.read(.init(path: path, content: .value(.unsigned(UInt64.max))))
		#expect(literal.encodingNode == .object([
			"path": .array([.object(["key": .string("Optional")])]),
			"value": .object(["kind": .string("unsigned"), "value": .string(String(UInt64.max))])
		]))
	}

	@Test func writeDistinguishesReviewCommitReadbackAndFailure() {
		let path = SBJResolvedKeyPath(keys: ["Quantity"])
		let pending = SBJPathResponse.write(.init(path: path, outcome: .awaitingReview))
		let committed = SBJPathResponse.write(.init(path: path, outcome: .committed(value: .signed(5))))
		let noReadback = SBJPathResponse.write(.init(path: path, outcome: .committed(value: nil)))
		let nullReadback = SBJPathResponse.write(.init(path: path, outcome: .committed(value: .null)))
		let denied = SBJPathResponse.failure(.init(path: path, reason: .unauthorized))
		let uncertain = SBJPathResponse.write(.init(path: path, outcome: .indeterminate))
		let address: SBJEncodingNode = .array([.object(["key": .string("Quantity")])])
		#expect(pending.encodingNode == .object(["path": address, "status": .string("awaitingReview")]))
		#expect(committed.encodingNode == .object(["path": address, "status": .string("committed"), "value": .object(["kind": .string("signed"), "value": .string("5")])]))
		#expect(noReadback.encodingNode == .object(["path": address, "status": .string("committed")]))
		#expect(nullReadback.encodingNode != noReadback.encodingNode)
		#expect(denied.encodingNode == .object(["path": address, "status": .string("failure"), "reason": .string("unauthorized")]))
		#expect(uncertain.encodingNode == .object(["path": address, "status": .string("indeterminate")]))
		let invalid = SBJPathResponse.failure(.init(path: path, reason: .validationFailed([.init(path: path, code: "range", description: "Outside allowed range")])))
		#expect(invalid.encodingNode == .object(["path": address, "status": .string("failure"), "reason": .string("validationFailed"), "issues": .array([.object(["path": address, "code": .string("range"), "description": .string("Outside allowed range")])])]))
	}
}
