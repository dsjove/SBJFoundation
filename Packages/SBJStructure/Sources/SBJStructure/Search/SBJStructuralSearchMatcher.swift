import Foundation
import SBJLocalization

/// One normalized query reused throughout a structural match.  In particular,
/// this avoids repeatedly allocating a full `String(describing:)` representation
/// for large structs/collections at every ancestor in the editor tree.
private struct SBJStructuralSearchMatcher {
	let originalQuery: String
	let normalizedQuery: String
	let traversalOptions: SBJTraversalOptions

	init?(_ search: String, traversalOptions: SBJTraversalOptions = .all) {
		guard let query = search.querify else { return nil }
		let normalized = query.normalizedSearchText
		guard !normalized.isEmpty else { return nil }
		self.traversalOptions = traversalOptions
		self.originalQuery = query
		self.normalizedQuery = normalized
	}

	func matchesText(_ text: String) -> Bool {
		text.normalizedSearchText.contains(normalizedQuery)
	}

	private func matchesStructured<Root: SBJStructured>(_ root: Root, depth: Int) -> Bool {
		Root.sbjProperties.contains { property in
			guard traversalOptions.includes(property) else { return false }
			return matchesText(property.displayName) || matchesText(property.sourceName) ||
				matches(property.value(in: root), depth: depth + 1, atomicOverride: SBJStructuralType.atomicityOverride(in: property.hints), elementAtomicOverride: SBJStructuralType.atomicityOverride(in: property.hints, element: true))
		}
	}

	func matches(_ value: Any, depth: Int = 0, atomicOverride: Bool? = nil, elementAtomicOverride: Bool? = nil) -> Bool {
		// Codable values should not form cycles in normal SBJStructure use, but
		// keep cyclic structural graphs from recursing without bound.
		guard depth < 64 else { return false }

		if case .optional? = SBJStructuralType.container(of: type(of: value)),
           let container = value as? any SBJStructuralValueContainer {
            return container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).contains {
                matches($0.value, depth: depth + 1, atomicOverride: atomicOverride, elementAtomicOverride: elementAtomicOverride)
            }
        }
        if SBJStructuralType.isAtomic(type(of: value), override: atomicOverride) {
            if let presentable = value as? any SBJTextPresentable { return matchesText(presentable.presentedValue) }
            return matchesText(SBJStructuralSummary.summary(of: value))
        }

		// Structured subjects have an explicit visibility boundary. Do not fall
		// back to reflection or a synthesized description for these values.
		if let structured = value as? any SBJStructured {
			return matchesStructured(structured, depth: depth)
		}
		if let associated = value as? any SBJStructuredEnum {
			if matchesText(associated.sbjCaseName) { return true }
			return associated.sbjActiveAssociatedChildren().contains {
				matchesText($0.title) || matches($0.value, depth: depth + 1)
			}
		}
		if let identifiable = value as? any SBJEnumCaseIdentifiable {
			return matchesText(identifiable.sbjCaseName) || matchesText(String(describing: value))
		}
		if let predicated = value as? any Predicated {
			return predicated.predicated(search: originalQuery)
		}

		if let searchable = value as? any SearchProtocol {
			return matchesText(searchable.text)
		}

		if let container = value as? any SBJStructuralValueContainer {
			return container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).contains { child in
				(child.dictionaryKey.map { matches($0, depth: depth + 1) } ?? false)
					|| matches(child.value, depth: depth + 1, atomicOverride: elementAtomicOverride)
			}
		}
		// Search-leaf types own this boundary. The matcher depends on the
		// capability rather than maintaining knowledge of concrete value types.
		if value is any SBJStructuralSearchAtomic {
			if let description = SBJValueDescription.describe(value) {
				return matchesText(description)
			}
			return matchesText(String(describing: value))
		}

		// Opaque types participate only through an explicit description contract.
		return SBJValueDescription.describe(value).map(matchesText) ?? false
	}


}

// MARK: - Internal structural/editor matching

/// Matches an arbitrary value for structural/editor search without first
/// constructing a recursive textual description of the entire value.
public func sbjPredicated<Value>(
	_ value: Value,
	search: String,
	traversalOptions: SBJTraversalOptions = .all
) -> Bool {
	guard let matcher = SBJStructuralSearchMatcher(search, traversalOptions: traversalOptions) else { return true }
	return matcher.matches(value)
}

public func sbjPredicated<Value>(
	label: String,
	value: Value,
	search: String,
	traversalOptions: SBJTraversalOptions = .all
) -> Bool {
	guard let matcher = SBJStructuralSearchMatcher(search, traversalOptions: traversalOptions) else { return true }
	return matcher.matchesText(label) || matcher.matches(value)
}
