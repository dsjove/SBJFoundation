#if DEBUG && canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Native structured query (opt-in)", .serialized)
@MainActor
struct SBJAIStructuredQueryLiveTests {
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SBJ_RUN_LIVE_QUERY_TESTS"] == "1"))
    func discoversDeclaredPath() async throws {
        try #require(SBJAIAvailability.state == .ready)
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .readOnly(read: {
            .init(id: "query-test", revision: 0, content: .init(), isolation: .valueSemantic, allowsEditing: false)
        }), domainInstructions: "Test document.")
        defer { coordinator.deactivate() }
        coordinator.activate()
        coordinator.submit("What is the key path for Servings? Reply with the path only.")
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(90))
        while coordinator.isResponding && clock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        try #require(!coordinator.isResponding, "Native query timed out")
        try #require(coordinator.messages.last?.speaker == .assistant)
        #expect(coordinator.messages.last?.text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "servings")
        #expect(coordinator.structureContext?.paths.contains("$/servings") == true)
        #expect(coordinator.frameworkTranscript?.contains("readValue") == true)
        #expect(coordinator.frameworkDiagnostics.contains { $0.hasPrefix("Native transcript tools:") && $0.contains("readCollectionState") })
        #expect(!coordinator.frameworkDiagnostics.contains { $0.hasPrefix("Tool registration mismatch:") })
    }
}
#endif
