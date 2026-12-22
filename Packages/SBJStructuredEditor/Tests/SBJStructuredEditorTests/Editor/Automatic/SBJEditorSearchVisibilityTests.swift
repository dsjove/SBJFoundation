#if DEBUG && !os(tvOS) && !os(watchOS)
import Testing
import SBJStructure
@testable import SBJStructuredEditor

struct SBJEditorSearchVisibilityTests {
	@Test func recursiveTextSearchHonorsReadOnlyFilter() {
		let fixture = SBJStructureSampleReadOnlyChild()
		let values: [Any] = [fixture, Optional.some(fixture) as Any, [fixture],
							 ["entry": fixture], SBJStructureSampleReadOnlyChoice.child(fixture)]
		for value in values {
			for query in ["immutable-token", "derived-token", "Derived"] {
				#expect(!SBJEditorSearchMatcher.matches(label: "Container", value: value, query: query, traversalOptions: .editor))
				#expect(SBJEditorSearchMatcher.matches(label: "Container", value: value, query: query, traversalOptions: .all))
			}
			for showsReadOnly in [false, true] {
				#expect(SBJEditorSearchMatcher.matches(label: "Container", value: value, query: "writable-token", traversalOptions: showsReadOnly ? .all : .editor))
				#expect(!SBJEditorSearchMatcher.matches(label: "Container", value: value, query: "excluded-token", traversalOptions: showsReadOnly ? .all : .editor))
			}
		}
	}
}
#endif
