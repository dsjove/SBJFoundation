/// Optional replaceable input service. Recognition output is natural language,
/// not a structural request. The service owns microphone permissions and capture.
@MainActor
public protocol SBJSpeechInput {
    func recognize() async throws -> String
    func finish()
    func cancel()
}

