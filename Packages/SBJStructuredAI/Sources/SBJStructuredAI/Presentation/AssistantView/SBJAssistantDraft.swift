import Observation

/// Draft edits are observed by the composer, not by the transcript or its host.
/// The host retains the reference for explicit send, reset and dictation actions.
@MainActor
@Observable
final class SBJAssistantDraft {
    var text = ""
}
