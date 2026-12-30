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

	@Test func discoveryGuidanceDistinguishesMembershipAndAmbiguity() throws {
		let dialogue = try #require(compose([.staticDiscovery, .runtimeReads]).contributions.first { $0.name == "communicationInstruction" }).text
		#expect(dialogue.contains("Each path selects one thing"))
		#expect(dialogue.contains("groupedAddresses are choices, not exact paths"))
		#expect(dialogue.contains("fullMatch means all supplied keys matched"))
		#expect(dialogue.contains("If a complete result has just one candidate and it is exactAddress, there is one match at that coverage"))
		#expect(dialogue.contains("Append a unique key from a complete member list. Use positions only in a complete list with ordered=true"))
		#expect(dialogue.contains("Retry resolve if noMatch or partialMatch leaves the target unclear"))
		#expect(dialogue.contains("Try different word forms or synonyms for unmatched or unrecognized keys"))
		#expect(dialogue.contains("complete=false means more matches may exist"))
		#expect(dialogue.contains("Refine with distinguishing keys or ask the user to choose"))
		#expect(dialogue.contains("Use read only for a needed current value"))
		#expect(dialogue.contains("Read also returns immediate member names"))
		#expect(dialogue.contains("String keys are literal; integer positions start at 1"))
	}

	@Test func directAssignmentGuidanceExplainsSufficientEvidenceAndWriteAuthority() throws {
		let capabilities: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations]
		for prospective in [false, true] {
			let instructions = SBJPathCommunicationInstructions(context: .init(
				capabilities: capabilities, domainInstructions: "", enablesNaturalConversation: true, verbosity: .concise,
				knowledgeGuidance: nil, encodingGuidance: nil, dataDefinition: nil, prospectiveAutomatic: prospective)).instructions
			let dialogue = try #require(instructions.contributions.first { $0.name == "communicationInstruction" }).text
			#expect(dialogue.contains("Use describe for missing meaning or child names, not to confirm a resolved path"))
			#expect(dialogue.contains("Use read only for a needed current value, such as a question or relative change"))
			#expect(dialogue.contains("To set a value, use write at the intended exactAddress with valueWritable=true"))
			#expect(dialogue.contains("hasValue=true means a direct value exists."))
			#expect(!dialogue.contains("hasChildren"))
			#expect(dialogue.contains("Use numbers for ordinary numeric values"))
			#expect(dialogue.contains("Write validates the assignment without a read or describe."))
			let routing = dialogue.split(separator: "\n")
			let write = try #require(routing.firstIndex { $0.contains("To set a value, use write") })
			let describe = try #require(routing.firstIndex { $0.hasPrefix("Use describe") })
			let read = try #require(routing.firstIndex { $0.hasPrefix("Use read") })
			#expect(write < describe && write < read)
			#expect(dialogue.contains("valueType and valueSummary describe it"))
			#expect(dialogue.contains("valueWritable=true marks assignment support"))
			#expect(dialogue.contains("Resolve related keys together in one request"))
			#expect(dialogue.contains("Use transform") == !prospective)
			#expect(dialogue.contains("host approval") == !prospective)
			#expect(dialogue.contains("awaitingReview means proposed, not executed") == !prospective)
			#expect(dialogue.contains("Tell the user to review the proposal in the app") == !prospective)
			#expect(dialogue.contains("Conversation is not host approval") == !prospective)
			#expect(dialogue.contains("Report completion only after successful execution") == !prospective)
			#expect(dialogue.contains("Never retry an indeterminate outcome"))
			#expect(dialogue.contains("not physical feedback") == prospective)
			#expect(dialogue.contains("without a verification read unless requested") == prospective)
		}
	}
	@Test func unavailableCapabilitiesDoNotAddOperationalGuidance() {
		let unavailable = compose([.calculations])
		#expect(!unavailable.contributions.contains { $0.name == "communicationInstruction" || $0.name == "exampleInstruction" })
		let staticOnly = compose([.staticDiscovery])
		let live = compose([.staticDiscovery, .runtimeReads, .mutations])
		#expect(staticOnly.contributions.first { $0.name == "communicationInstruction" }?.text != live.contributions.first { $0.name == "communicationInstruction" }?.text)
	}

	@Test func commandGuidanceTracksRegistrationAndReview() {
		let guidance = compose([.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations, .commands]).text
		#expect(guidance.contains("Use invoke"))
		#expect(guidance.contains("Use transform"))
		#expect(!guidance.contains("To set a value, use write"))
		#expect(!guidance.contains("Write validates the assignment without a read or describe."))
		#expect(guidance.contains("Dispatch does not confirm execution"))
	}

	@Test func prospectiveCommandGuidanceRetainsWriteAndCommandApproval() {
		let capabilities: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations, .commands]
		let guidance = SBJPathCommunicationInstructions(context: .init(
			capabilities: capabilities, domainInstructions: "", enablesNaturalConversation: true, verbosity: .concise,
			knowledgeGuidance: nil, encodingGuidance: nil, dataDefinition: nil, prospectiveAutomatic: true)).instructions.text
		#expect(guidance.contains("To set a value, use write"))
		#expect(guidance.contains("Use invoke"))
		#expect(!guidance.contains("Use transform"))
		#expect(guidance.contains("awaitingReview means proposed, not executed"))
		#expect(guidance.contains("not physical feedback"))
	}

	@Test(arguments: [false, true])
	func disclosedVocabularyDoesNotRestrictResolveKeys(aliases: Bool) throws {
		let knowledge = SBJKnowledgeIntegrationStrategy(configuration: .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: aliases))))
		let staticOnly: SBJAIInstructions.Capabilities = [.staticDiscovery]
		let live = staticOnly.union([.runtimeSelection, .runtimeReads])
		for capabilities in [staticOnly, live] {
			let disclosed = try #require(knowledge.pathGuidance(capabilities: capabilities, rootName: "Recipe", hasDataDefinition: true))
			#expect(disclosed.contains("even when absent from DataDefinition"))
			#expect(disclosed.contains("Use DataDefinition aliases as hints for primary names on resolve or retry.") == aliases)
			#expect(disclosed.contains("Include names even when absent from DataDefinition"))
			#expect(disclosed.contains("live member names") == capabilities.contains(.runtimeSelection))
			#expect(disclosed.contains("omitted declarations") == !capabilities.contains(.runtimeSelection))
			let discovery = try #require(knowledge.pathGuidance(capabilities: capabilities, rootName: "Recipe", hasDataDefinition: false))
			#expect(!discovery.contains("DataDefinition"))
		}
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
					#expect(dialogue.contains("Resolve related keys together in one request"))
					#expect(!dialogue.contains("Try a single key"))
					#expect(!dialogue.contains("not values to set"))
					#expect(dialogue.contains("unmatched") && dialogue.contains("unrecognized"))
					#expect(!dialogue.contains("DataDefinition"))
					#expect(instructions.text.contains("DataDefinition") == disclosed)
					#expect(dialogue.contains("Use read") == capabilities.contains(.runtimeReads))
					#expect(dialogue.contains("Create requested values as strings matching valueFormat") == capabilities.contains(.mutations))
					#expect(dialogue.contains("host approval") == capabilities.contains(.mutations))
					#expect(dialogue.contains("Write validates the assignment without a read or describe.") == capabilities.contains(.mutations))
					#expect(!instructions.text.contains("Information Source"))
					if capabilities.contains(.mutations) {
						#expect(dialogue.contains("Use transform") )
						#expect(dialogue.contains("To set a value, use write"))
					} else {
						#expect(!dialogue.contains("atomic changes"))
					}
				}
			}
		}
	}
}
