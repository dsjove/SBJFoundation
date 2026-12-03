/// Native tool argument conventions and lifecycle outcomes, independent of encoding.
enum SBJAINativeToolGuidance {
    static let nativePathGuide = "Root-relative key path as an array of strings; omit the root. Use declared field names and member keys; * means an unknown member."
    static let memberNegotiation = "On memberRequired, insert or replace the member key at the indicated one-based component position, using returned keys. Never guess a member. Error or unavailable status is not a value."
    static let mutationProcedure = "Changes require user approval except count and countMembers. Wait for status applied or rejected or error. After review finish the turn; do not call further tools."
    static let staleToolResult = "The document snapshot is no longer current. Finish this turn."
    static let duplicateMutation = "Only one reviewed change is allowed per turn."
    static let mutationApplied = "status: applied"
    static let mutationRejected = "status: rejected"
    static let resultTooLarge = "Result too large. Select a more specific field."
}
