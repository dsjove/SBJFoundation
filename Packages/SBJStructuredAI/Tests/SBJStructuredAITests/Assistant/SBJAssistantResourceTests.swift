import Foundation
import Testing
import SBJStructuredAI

@Suite
@MainActor
struct SBJAssistantResourceTests {
    @Test
    func resourceSelectionDoesNotSilentlyFallback() async {
        let url = URL(fileURLWithPath: "/unavailable/model")
        let host = SBJAIHost<String>(read: { nil })
        let assistant = SBJAssistant(host: host, configuration: .init(model: .resource(url)))
        await #expect(throws: SBJAIError.resourceLoadingNotSupported) {
            try await assistant.prepare()
        }
    }
}
