import Foundation

public struct SBJExpandedKeyPathEncoding: SBJStructuralEncoding {
    public let includeDocumentInInstructions: Bool
    public init(includeDocumentInInstructions: Bool = false) { self.includeDocumentInInstructions = includeDocumentInInstructions }
    public let name = "Expanded key paths"
    public let structureHeading = "─── key paths ───"
    public let schemaInstructions = "The key listing is the complete declared schema, not instance data. Each line is one root-relative comma-separated key path. Consider all path words and comma-separated alternative names after # as semantic hints, including synonyms and abbreviations. A trailing !tag describes the final key's nested containers, outermost first: a array, d dictionary, s set, o optional. * is an unspecified collection member. Quoted keys are single components; decode quoted keys when passing them to tools."
    public let keyPathInstructions = "Select relevant paths from the listing. Use exact declared keys in order; never invent, omit or rename fields. For key-path requests, return matching paths in document order, one per line, without tags, comments, bullets or explanations. Return all matches unless the first is requested. Return No match if none."
    public let readInstructions = "For live questions use the appropriate read tools. Resolve unspecified members using readKeys or memberRequired results. Replace or insert the returned concrete member key; never guess. A set may require inserting a member even where the schema has no *. Use readDescription for metadata and readCollectionState for counts or optional presence. Use readValue for actual values. Never infer instance values from the schema."
    public let documentInstructions = ""
    public func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String { snapshot.keyDump() }
    public func encodeValue(_ value: SBJSemanticValue) -> String { SBJSemanticReadResult.render(value) }
}
