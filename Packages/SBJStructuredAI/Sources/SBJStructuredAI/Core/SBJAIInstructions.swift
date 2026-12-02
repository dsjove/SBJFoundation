import Foundation

/// Model instructions and tool-specific descriptions. A tool's instructions
/// are transmitted only when that native tool is registered.
enum SBJAIInstructions {
    static var session: String { SBJExpandedKeyPathEncoding().instructions.joined(separator: "\n") }
    static var structureHeading: String { SBJExpandedKeyPathEncoding().structureHeading + "\n" }
    static func baseInstructions(domain: String) -> String {
        SBJExpandedKeyPathEncoding().baseInstructions(domain: domain)
    }
    static func completeInstructions(domain: String, keyDump: String) -> String {
        baseInstructions(domain: domain) + "\n\n" + structureHeading + keyDump
    }

    static let readCollectionStateName = "readCollectionState"
    static let readCollectionStateDescription = "Read collection count, member count, or optional presence and state. " + memberNegotiation
    static let nativePathGuide = "Root-relative key path as an array of strings; omit the root. Use declared field names and member keys; * means an unknown member."
    static let memberNegotiation = "On memberRequired, insert or replace the member key at the indicated one-based component position, using returned keys. Never guess a member. Error or unavailable status is not a value."
    static let readValueProcedure = "Read current values only through this tool. The value field contains data; status unset, inactive, missing or empty describes availability."
    static let readKeysProcedure = "List keys before selecting an unknown collection member. Use the returned key, not its title. @n is a one-based array ordinal. Content selectors: where content has:text or where content is:text; unique match only. Copy literal: keys unchanged."
    static let readDescriptionProcedure = "Read field meaning, type, constraints and choices. * can select declared member metadata without selecting an instance."
    static let mutationProcedure = "Changes require user approval except count and countMembers. Wait for status applied or rejected or error. After review finish the turn; do not call further tools."
    static let mutateValueName = "mutateValue"
    static let mutateValueDescription = "Replace one leaf after user approval. " + mutationProcedure + " " + memberNegotiation
    static let mutationValueGuide = "New value as text; enum case name; measurement amount in its current unit."
    static let mutateCollectionName = "mutateCollection"
    static let mutateCollectionDescription = "Count or propose a collection edit. Omit value to create a default member. " + mutationProcedure + " " + memberNegotiation
    static let collectionOperationGuide = "count (optional presence), countMembers (contents), add, insert, remove, replace, move, duplicate, clear, put (dictionary), set/clearOptional (optional wrapper)."
    static let collectionMemberGuide = "Existing collection member key, @ordinal or content selector; raw new dictionary key for add/put; @1 for existing optional."
    static let collectionPositionGuide = "One-based insertion or final move position."
    static let collectionValueGuide = "Scalar text. Omit for default initialization; edit fields in later turns."
    static let staleToolResult = "The document snapshot is no longer current. Finish this turn."
    static let duplicateMutation = "Only one reviewed change is allowed per turn."
    static let mutationApplied = "status: applied"
    static let mutationRejected = "status: rejected"
    static func expectedField(_ position: Int) -> String { "Key \(position) must select a field, not a collection member." }
    static let invalidOrdinal = "Ordinals apply only to arrays. Use a member key."
    static let readValueName = "readValue"
    static let readValueDescription = "Read a document value. " + readValueProcedure + " " + memberNegotiation
    static let valuePathGuide = nativePathGuide
    static func unavailableValue(_ type: Any.Type) -> String { "No semantic read adapter for \(type)." }
    static let readKeysName = "readKeys"
    static let readKeysDescription = "List collection member keys. " + readKeysProcedure + " " + memberNegotiation
    static let collectionPathGuide = nativePathGuide
    static let notCollection = "Selected field is not a collection."
    static let insertMember = "Insert a collection member key before the field name."
    static let replaceMember = "Select a member key from the returned keys."
    static let ambiguousMember = "Collection name is ambiguous. Select an available ordinal or key."
    static let readDescriptionName = "readDescription"
    static let readDescriptionDescription = readDescriptionProcedure
    static let descriptionPathGuide = nativePathGuide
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
    static let resultTooLarge = "Result too large. Select a more specific field."
    static let notCountable = "Selected value is not a collection or optional."
    static let unsupportedOperation = "Unsupported tool operation."
    static func graphTooDeep(_ path: String) -> String { "The structural graph is recursive or exceeds the supported traversal depth at \(path)." }
    static func duplicatePath(_ path: String) -> String { "The structural graph has a duplicate internal path: \(path)." }
    static let noDocument = "No document is available."
    static func inconsistentPayload(_ path: String) -> String { "Generated associated-value metadata is inconsistent at \(path)." }
}
