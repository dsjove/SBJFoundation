import Foundation
import SBJLocalization
import Testing
@testable import SBJStructuredSemantics

struct SBJPathEvidenceTests {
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
	@Test func literalAndGroupedPathsPreserveOwnership() throws {
		let literal = SBJResolvedKeyPath(keys: ["Owner", "0", "*", "a/b~c", "Name"])
		#expect(literal.keys == ["Owner", "0", "*", "a/b~c", "Name"])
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
	}

	@Test func incompleteAndAbsentEvidenceIsNotAnInvalidOrNullAddress() throws {
		let concrete = try SBJResolutionCandidate(path: [.key("Items"), .alternatives(["A", "B"]), .key("Name")], weight: 0.6,
			unmatchedKeys: ["Unknown", "Unknown"], resolved: true, complete: false)
		let partial = try SBJResolutionCandidate(path: [.key("Items")], weight: 0.4,
			unmatchedKeys: ["Name"], resolved: false, complete: false)
		let result = SBJResolutionResult(candidates: [concrete, partial], unrecognizedKeys: ["Unknown", "Unknown"], searchComplete: true)
		#expect(!result.complete)
		#expect(result.unrecognizedKeys == ["Unknown", "Unknown"])
		#expect(concrete.containsResolvedPath(.init(keys: ["Items", "A", "Name"])))
		#expect(!partial.containsResolvedPath(.init(keys: ["Items"])))
		#expect(!SBJResolutionResult(candidates: [], unrecognizedKeys: [], searchComplete: false).complete)
		let root = try SBJResolutionCandidate(path: [], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		#expect(root.containsResolvedPath(.init(keys: [])))
		#expect(!root.containsResolvedPath(.init(keys: [""])))
		let path = SBJResolvedKeyPath(keys: ["Optional"])
		#expect(SBJPathReadResult(path: path, content: .value(.null)) != SBJPathReadResult(path: path, content: .state(.unset)))
	}

	@Test func fullAddressSurvivesIncompleteSearch() throws {
		let candidate = try SBJResolutionCandidate(path: [.key("Servings")], weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		let result = SBJResolutionResult(candidates: [candidate], unrecognizedKeys: [], searchComplete: false)
		#expect(!result.searchComplete)
		#expect(result.expansionsComplete)
		#expect(!result.complete)
		#expect(result.addressableMatchingCandidates == [candidate])
	}

	@Test func descriptionPreservesDomainMeaningWithoutRecursiveChildren() {
		let description = SBJPathDescription(path: .init(keys: ["Ingredients"]),
			nomenclature: .init(title: "Ingredients", semanticType: "Ingredient", summary: "Food", children: ["name": .init(title: "Name")]),
			children: ["Name", "0", "*"], complete: false)
		#expect(description.nomenclature.semanticType == "Ingredient")
		#expect(description.nomenclature.summary == "Food")
		#expect(description.nomenclature.children.isEmpty)
		#expect(description.children == ["Name", "0", "*"])
		#expect(!description.complete)
	}
}
