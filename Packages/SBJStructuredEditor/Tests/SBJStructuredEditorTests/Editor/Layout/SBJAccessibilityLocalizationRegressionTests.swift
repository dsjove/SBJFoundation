import Testing
@testable import SBJStructuredEditor

@Suite("Accessibility and localization regression contract")
struct SBJAccessibilityLocalizationRegressionTests {
	#if !os(tvOS) && !os(watchOS)
	@Test func spokenFieldStatePreservesEveryStructuralCue() throws {
		let label = "Sample field"
		func spoken(_ changed: Bool, _ hasContent: Bool?, _ invalid: Bool) -> String {
			SBJEditorAccessibilitySemantics.spokenLabel(
				label: label, isChanged: changed, hasContent: hasContent, isInvalid: invalid)
		}
		#expect(spoken(false, true, false) == label)
		#expect(spoken(false, nil, false) == label)
		let changed = spoken(true, true, false)
		let empty = spoken(false, false, false)
		let invalid = spoken(false, true, true)
		let cues = [changed, empty, invalid]
		#expect(Set(cues).count == 3)
		for cue in cues {
			#expect(cue.hasPrefix(label + ", "))
			#expect(cue.count > label.count + 2)
		}
		let combined = [label] + cues.map { String($0.dropFirst(label.count + 2)) }
		#expect(spoken(true, false, true) == combined.joined(separator: ", "))
		let fallback = SBJEditorAccessibilitySemantics.spokenLabel(
			label: "", isChanged: false, hasContent: nil, isInvalid: false)
		#expect(!fallback.isEmpty)
	}
	#endif

	@Test func itemIdentitySurvivesPositionChange() {
		let parent = SBJEditTraversalContext.root.descended(property: "Ingredients")
		let before = parent.descended(stableIdentifier: "ingredient-42", index: 0)
		let after = parent.descended(stableIdentifier: "ingredient-42", index: 4)

		#expect(before.itemIdentifier == after.itemIdentifier)
		#expect(before.indexPath != after.indexPath)
		#expect(before.treeLevel == after.treeLevel)
	}

	@Test func distinctItemsNeverShareIdentityAtSamePosition() {
		let parent = SBJEditTraversalContext.root.descended(property: "Ingredients")
		let first = parent.descended(stableIdentifier: "ingredient-1", index: 0)
		let replacement = parent.descended(stableIdentifier: "ingredient-2", index: 0)

		#expect(first.itemIdentifier != replacement.itemIdentifier)
		#expect(first.indexPath == replacement.indexPath)
	}

}
