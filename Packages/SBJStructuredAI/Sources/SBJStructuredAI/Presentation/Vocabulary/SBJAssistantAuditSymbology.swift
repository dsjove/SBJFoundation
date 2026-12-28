import SBJLocalization

/// Communication and outline symbols, shared by the audit and its help.
public enum SBJAssistantAuditSymbology: SBJSymbolSet {
	public static let all: [String: SBJSymbol] = [
		"user": .system("person.fill"),
		"assistant": .system("bubble.left.fill"),
		"framework": .system("gearshape.fill"),
		"model": .system("sparkles"),
		"actor": .system("cylinder.fill"),
		"host": .system("app.fill"),
		"direction": .system("arrow.right"),
		"outlineBullet": .system("circle.fill"),
	]
}
