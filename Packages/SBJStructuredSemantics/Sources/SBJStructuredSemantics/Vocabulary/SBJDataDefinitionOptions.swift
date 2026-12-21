/// Independent static vocabulary selection. Primary names are always included.
public struct SBJDataDefinitionOptions: Sendable, Equatable {
    public let aliases: Bool
    public let summary: Bool
    public let description: Bool
    public let structural: Bool
    public let enumValues: Bool

    public init(
		aliases: Bool = false,
		summary: Bool = false,
		description: Bool = false,
		structural: Bool = false,
		enumValues: Bool = false
	) {
        self.aliases = aliases
        self.summary = summary
        self.description = description
        self.structural = structural
        self.enumValues = enumValues
    }
}
