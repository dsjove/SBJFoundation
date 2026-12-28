import SBJStructure
import SBJLocalization
#if !os(tvOS) && !os(watchOS)
/// Apply the editor's structural visibility policy to the shared search implementation.
enum SBJEditorSearchMatcher {
	static func matches(
		label: String,
		value: Any,
		query: String,
		traversalOptions: SBJTraversalOptions
	) -> Bool {
		sbjPredicated(label: label, value: value, search: query,
					  traversalOptions: traversalOptions)
	}

	/// Flat editor rows match their own label or logical value. Descendants
	/// match independently; a read-only descendant cannot reveal a parent.
	static func matchesOccurrence(
		label: String,
		value: Any,
		query: String,
		traversalOptions: SBJTraversalOptions
	) -> Bool {
		let type = Swift.type(of: value)
		if SBJStructuralType.valueCapabilities(of: type, options: traversalOptions).hasValue {
			return matches(label: label, value: value, query: query, traversalOptions: traversalOptions)
		}
		if let selected = SBJEditorEnumCaseInformation.info(for: value) {
			return matches(label: label, value: selected.title, query: query, traversalOptions: traversalOptions)
		}
		return label.predicated(search: query)
	}

}
#endif
