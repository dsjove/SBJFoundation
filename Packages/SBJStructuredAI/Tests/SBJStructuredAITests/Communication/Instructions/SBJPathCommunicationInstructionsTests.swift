import Testing
@testable import SBJStructuredAI

@Suite("Path instruction composition")
struct SBJPathCommunicationInstructionsTests {
	private func compose(_ capabilities: SBJAIInstructions.Capabilities) -> SBJAIInstructions {
		SBJPathCommunicationInstructions(context: .init(capabilities: capabilities,
			domainInstructions: "", enablesNaturalConversation: true, verbosity: .standard,
			knowledgeGuidance: nil, encodingGuidance: nil, dataDefinition: nil)).instructions
	}

	@Test func canonicalGuidanceOmitsExamples() {
		#expect(!compose([.staticDiscovery]).contributions.contains { $0.name == "exampleInstruction" })
	}

	@Test func unavailableCapabilitiesDoNotAddOperationalGuidance() {
		let unavailable = compose([.calculations, .commands])
		#expect(!unavailable.contributions.contains { $0.name == "communicationInstruction" || $0.name == "exampleInstruction" })
		let staticOnly = compose([.staticDiscovery])
		let live = compose([.staticDiscovery, .runtimeReads, .mutations])
		#expect(staticOnly.contributions.first { $0.name == "communicationInstruction" }?.text != live.contributions.first { $0.name == "communicationInstruction" }?.text)
	}

	@Test func dialogueGuidanceTracksAvailableToolsAndVocabulary() throws {
		let staticOnly: SBJAIInstructions.Capabilities = [.staticDiscovery]
		let live: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads]
		let knowledge = SBJKnowledgeIntegrationStrategy(configuration: .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: true))))
		for capabilities in [staticOnly, live, live.union(.mutations)] {
			do {
				for disclosed in [false, true] {
					let instructions = SBJPathCommunicationInstructions(context: .init(
						capabilities: capabilities,
						domainInstructions: "",
						enablesNaturalConversation: true,
						verbosity: .concise,
						knowledgeGuidance: knowledge.pathGuidance(capabilities: capabilities, rootName: "Recipe", hasDataDefinition: disclosed),
						encodingGuidance: nil,
						dataDefinition: disclosed ? "DataDefinition: Servings" : nil
					)).instructions
					let dialogue = try #require(instructions.contributions.first { $0.name == "communicationInstruction" }).text
					#expect(dialogue.contains("resolve") && dialogue.contains("describe"))
					#expect(dialogue.contains("single key"))
					#expect(dialogue.contains("unmatched") && dialogue.contains("unrecognized"))
					#expect(dialogue.contains("DataDefinition") == disclosed)
					#expect(dialogue.contains("Use read") == capabilities.contains(.runtimeReads))
					#expect(dialogue.contains("host approval") == capabilities.contains(.mutations))
					#expect(!instructions.text.contains("Information Source"))
					if capabilities.contains(.mutations) {
						#expect(dialogue.contains("Use transform") )
						#expect(dialogue.contains("Use write"))
					} else {
						#expect(!dialogue.contains("atomic changes"))
					}
				}
			}
		}
	}
}
