import Testing
@testable import SBJStructuredAI

@Suite("Path instruction composition")
struct SBJPathCommunicationInstructionsTests {
    private func compose(_ capabilities: SBJAIInstructions.Capabilities, examples: Bool) -> SBJAIInstructions {
        SBJPathCommunicationInstructions(context: .init(capabilities: capabilities,
            communication: .autonomous, tooling: .consolidated, domainInstructions: "", verbosity: .standard,
            knowledgeGuidance: nil, encodingGuidance: nil, dataDefinition: nil, includesExamples: examples)).instructions
    }

    @Test func examplesAreIndependentOfRequiredGuidance() {
        let enabled = compose([.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations], examples: true)
        let disabled = compose([.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations], examples: false)
        #expect(enabled.contributions.contains { $0.name == "exampleInstruction" })
        #expect(!disabled.contributions.contains { $0.name == "exampleInstruction" })
        #expect(enabled.contributions.filter { $0.name != "exampleInstruction" }.map(\.text) == disabled.contributions.map(\.text))
    }

    @Test func unavailableCapabilitiesDoNotAddOperationalGuidance() {
        let unavailable = compose([.calculations, .commands], examples: true)
        #expect(!unavailable.contributions.contains { $0.name == "communicationInstruction" || $0.name == "exampleInstruction" })
        let staticOnly = compose([.staticDiscovery], examples: false)
        let live = compose([.staticDiscovery, .runtimeReads, .mutations], examples: false)
        #expect(staticOnly.contributions.first { $0.name == "communicationInstruction" }?.text != live.contributions.first { $0.name == "communicationInstruction" }?.text)
    }
}
