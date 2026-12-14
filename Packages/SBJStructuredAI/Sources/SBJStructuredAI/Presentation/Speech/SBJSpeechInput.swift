/// Optional replaceable input service. Recognition output is natural language,
/// not a structural request. The service owns microphone permissions and capture.
@MainActor
public protocol SBJSpeechInput {
    /// Invoke onRecording once capture is active and finish() is safe. Return final
    /// recognition text only; cancel() invalidates the pending recognition.
    func recognize(onRecording: @escaping @MainActor () -> Void) async throws -> String
    func finish()
    func cancel()
}

