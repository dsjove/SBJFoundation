/// Optional replaceable output service. Speech does not grant authorization.
@MainActor
public protocol SBJSpeechOutput {
    func speak(_ text: String) async throws
    func cancel()
}

