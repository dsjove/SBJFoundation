import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// Read-only presentation never manufactures a writable binding. Compound values
/// use the shared semantic walker, rather than printing their private Swift state.
@MainActor
enum SBJEditorReadOnlyValue {
	static func text(
		_ value: Any,
		hints: [SBJPropertyHint] = [],
		constraints: [SBJPropertyConstraint] = [],
		traversalOptions: SBJTraversalOptions = .all
	) -> String {
		// Preserve the original collection policy when an optional wraps a collection.
		if case .optional? = SBJStructuralType.container(of: type(of: value)),
		   let container = value as? any SBJStructuralValueContainer {
			guard let child = container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).first else { return "—" }
			return text(child.value, hints: hints, constraints: constraints, traversalOptions: traversalOptions)
		}
		if let observation = SBJEditorProjectedProperty.observation(value, override: SBJStructuralType.atomicityOverride(in: hints)) {
			return SBJEditorProjectedProperty.text(observation)
		}
		if SBJStructuralType.isAtomic(type(of: value), override: SBJStructuralType.atomicityOverride(in: hints)) { return SBJStructuralSummary.summary(of: value) }
		if value is any SBJStructuralSearchAtomic {
			return SBJValueDescription.describe(value) ?? String(describing: value)
		}
		let descendants = SBJStructuralValueWalker.children(
			of: value, identityPath: [], locationPath: [], displayPath: [],
			isPositional: false, ancestorsWritable: false,
			itemTitleKey: SBJStructuralCollectionKeys.title(in: hints),
			identityKeyPath: SBJStructuralCollectionKeys.identityKeyPath(in: hints),
			atomicOverride: SBJStructuralType.atomicityOverride(in: hints),
			elementAtomicOverride: SBJStructuralType.atomicityOverride(in: hints, element: true),
			options: traversalOptions.union(.semanticPossession)
		)
		if !descendants.isEmpty {
			var compactOwners: [[String]] = []
			let description = descendants.compactMap { occurrence -> String? in
				guard !compactOwners.contains(where: { occurrence.identityPath.starts(with: $0) }) else { return nil }
				if let observation = SBJEditorProjectedProperty.observation(occurrence.value, override: SBJStructuralType.atomicityOverride(in: occurrence.hints)) {
					compactOwners.append(occurrence.identityPath)
					return occurrence.displayPath.joined(separator: " • ") + ": " + SBJEditorProjectedProperty.text(observation)
				}
				if SBJStructuralType.isAtomic(occurrence.valueType, override: SBJStructuralType.atomicityOverride(in: occurrence.hints)) {
					return occurrence.displayPath.joined(separator: " • ") + ": " + SBJStructuralSummary.summary(of: occurrence.value)
				}
				guard occurrence.value is any SBJStructuralSearchAtomic,
					  let description = SBJValueDescription.describe(occurrence.value) else { return nil }
				return occurrence.displayPath.joined(separator: " • ") + ": " + description
			}.joined(separator: "\n")
			return description.isEmpty ? "—" : description
		}
		if let value = value as? any SBJEnumCaseIdentifiable { return value.sbjCasePrimaryName }
		if value is any SBJStructuralValueContainer {
			return "—"
		}
		if value is any SBJStructured { return "—" }
		// Opaque values must explicitly provide a public description; do not reflect fields.
		return (value as? any CustomStringConvertible)?.description ?? "—"
	}
}
#endif
