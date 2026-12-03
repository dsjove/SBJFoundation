import Foundation

/// Text describing semantic resolution and declared metadata; independent of model and encoding.
enum SBJSemanticMessages {
    static func expectedField(_ position: Int) -> String { "Key \(position) must select a field, not a collection member." }
    static let invalidOrdinal = "Ordinals apply only to arrays. Use a member key."
    static func unavailableValue(_ type: Any.Type) -> String { "No semantic read adapter for \(type)." }
    static let notCollection = "Selected field is not a collection."
    static let insertMember = "Insert a collection member key before the field name."
    static let replaceMember = "Select a member key from the returned keys."
    static let ambiguousMember = "Collection name is ambiguous. Select an available ordinal or key."
    static let memberNameDescription = "Name identifying this collection member"
    static let dictionaryEntryDescription = "Dictionary entry with typed key and value."
    static let enumCaseDescription = "Source-level enum case"
    static func titleDescription(_ title: String) -> String { "Title: \(title)" }
    static func aliasesDescription(_ aliases: [String]) -> String { "Aliases: " + aliases.joined(separator: ", ") }
    static func casesDescription(_ cases: [String]) -> String { "Cases: " + cases.joined(separator: ", ") }
    static func propertyTypeDescription(_ type: Any.Type, category: String) -> String { "Swift type: \(type); category: \(category)" }
    static func propertyAccessDescription(stored: Bool, writable: Bool) -> String {
        "\(stored ? "Stored" : "Computed"), \(writable ? "writable in the application" : "read-only")"
    }
    static let notCountable = "Selected value is not a collection or optional."
    static let unsupportedOperation = "Unsupported tool operation."
    static func graphTooDeep(_ path: String) -> String { "The structural graph is recursive or exceeds the supported traversal depth at \(path)." }
    static func duplicatePath(_ path: String) -> String { "The structural graph has a duplicate internal path: \(path)." }
    static let noDocument = "No document is available."
    static func inconsistentPayload(_ path: String) -> String { "Generated associated-value metadata is inconsistent at \(path)." }
}
