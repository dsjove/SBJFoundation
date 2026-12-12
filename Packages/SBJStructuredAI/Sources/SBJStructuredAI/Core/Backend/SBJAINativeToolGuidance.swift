/// Native tool argument conventions and lifecycle outcomes, independent of encoding.
enum SBJAINativeToolGuidance {
    static let nativePathGuide = """
        Array of canonical path components; omit the document name and decode quoted components.
        For live operations, supply the selected member key for each traversed collection; never use * as a live key.
        For readDescription, * selects array or dictionary member metadata. discoverStructure uses its own template-path contract.
        """
    static let staleToolResult = "The document snapshot is no longer current. Finish this turn."
    static let duplicateMutation = "Only one reviewed change is allowed per turn."
    static let mutationApplied = "status: applied"
    static let mutationRejected = "status: rejected"
    static let mutationDenied = "status: denied"
    static let editingDenied = "Editing is not authorized for this document."
    static let resultTooLarge = "Result too large. Select a more specific field."
}
