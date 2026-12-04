import Foundation

public struct SBJExpandedKeyPathEncoding: SBJStructuralEncoding {
    public let includeDocumentInInstructions: Bool
    public init(includeDocumentInInstructions: Bool = false) { self.includeDocumentInInstructions = includeDocumentInInstructions }
    public let name = "Expanded key paths"
    public let structureHeading = "─── key paths ───"
    public let schemaInstructions = "Each schema line is a root-relative comma-separated key path. Comments after # list alternative field names and abbreviations. Trailing tags describe the final field's containers, outermost first: a array, d dictionary, s set, o optional. * denotes an unspecified array or dictionary member. Quoted keys are single components; decode quotes for tool arguments."
    public let keyPathInstructions = "Only when key paths are requested, select matching paths using names and aliases. Preserve exact declared components and order. Return one path per line without tags, comments or annotations. Return all matches unless the first is requested; return No match only if none exist."
    public let documentInstructions = ""
    public func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String { snapshot.schemaEntries().map(\.text).joined(separator: "\n") }
    public func encodeValue(_ value: SBJSemanticValue) -> String { SBJSemanticReadResult.render(value) }
}
