import Foundation

public struct SBJExpandedKeyPathEncoding: SBJStructuralEncoding {
    public let includeDocumentInInstructions: Bool
    public init(includeDocumentInInstructions: Bool = false) { self.includeDocumentInInstructions = includeDocumentInInstructions }
    public let name = "Expanded key paths"
    public let structureHeading = "─── key paths ───"
    public let schemaInstructions = """
        Each schema line is a comma-separated key path.
        Comments (#) list aliases.
        Trailing tags: a array, d dictionary, s set, o optional; outermost first.
        * represents an unspecified array or dictionary member.
        Quoted components are single components.
        """
    public let keyPathInstructions = """
        For key path requests, match field names and aliases.
        Return matching paths in document order, one per line, without tags or comments.
        Return No match only if none exist.
        """
    public let documentInstructions = ""
    public func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String { snapshot.schemaEntries().map(\.text).joined(separator: "\n") }
    public func encodeValue(_ value: SBJSemanticValue) -> String { SBJSemanticReadResult.render(value) }
}
