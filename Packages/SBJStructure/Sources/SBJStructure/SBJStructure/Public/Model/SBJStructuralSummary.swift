import SBJLocalization

/// Deterministic description, independent of interaction scope. A domain summary
/// takes precedence; generic fallbacks avoid recursively dumping possessions.
public enum SBJStructuralSummary {
	public static func summary(of value: Any) -> String {
		if let presented = value as? any SBJTextPresentable { return presented.summary }
		let type = Swift.type(of: value)
		if case .optional? = SBJStructuralType.container(of: type),
		   let container = value as? any SBJStructuralValueContainer {
			return container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).first
				.map { summary(of: $0.value) } ?? "Not specified"
		}
		if let count = SBJStructuralType.collectionCount(of: value) { return String(count) }
		if let name = SBJCollectionItemIdentification.declaredName(for: value) { return name }
		if let enumeration = value as? any SBJEnumCaseIdentifiable { return enumeration.sbjCaseName }
		if !(value is any SBJStructured), let description = SBJValueDescription.describe(value) { return description }
		return SBJStructuralType.primaryName(of: type)
	}
}
