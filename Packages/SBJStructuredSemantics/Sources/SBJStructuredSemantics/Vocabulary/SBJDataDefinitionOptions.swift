/// Independent static vocabulary selection. Primary names are always included.
public struct SBJDataDefinitionOptions: Sendable, Equatable {
    public let aliases: Bool
    public let summary: Bool
    public let description: Bool
    public let structural: Bool
    /// Include static enum case names and their selected nomenclature (off by default).
    public let enumValues: Bool

    public init(aliases: Bool = true, summary: Bool = false, description: Bool = false, structural: Bool = false, enumValues: Bool = false) {
        self.aliases = aliases
        self.summary = summary
        self.description = description
        self.structural = structural
        self.enumValues = enumValues
    }
}
