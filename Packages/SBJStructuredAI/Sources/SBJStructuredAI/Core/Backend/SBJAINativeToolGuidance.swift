/// Native tool argument conventions and lifecycle outcomes, independent of encoding.
enum SBJAINativeToolGuidance {
    static let nativePathGuide = """
        Key path components as strings; omit document and decode quoted components.
        For current data, use a member key for each traversed collection.
        Only readDescription uses * to select array or dictionary member metadata.
        """
    static let staleToolResult = "The document snapshot is no longer current. Finish this turn."
    static let duplicateMutation = "Only one reviewed change is allowed per turn."
    static let mutationApplied = "status: applied"
    static let mutationRejected = "status: rejected"
    static let resultTooLarge = "Result too large. Select a more specific field."
}
