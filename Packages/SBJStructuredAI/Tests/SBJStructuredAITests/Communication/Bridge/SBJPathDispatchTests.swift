#if DEBUG
import Foundation
import SBJStructure
import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Resolved-path assistant dispatch")
@MainActor
struct SBJPathDispatchTests {
	@MainActor private final class Document {
		var content = SBJStructureSampleModel()
		var revision = 1
		var commits = 0
		var connected = true
		func read() -> SBJStructuralDocument<SBJStructureSampleModel> {
			.init(id: "path-dispatch", revision: revision, content: content, isolation: .valueSemantic, allowsEditing: true)
		}
	}

	@Test func initialLiveRegistrationIsWarmedWithoutDisclosingValuesAndReused() async throws {
		let document = Document()
		document.content.substitutions = ["user-specific-name": "private-live-value"]
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 20
		let assistant = SBJAssistant(host: SBJAIHost(read: { document.read() }, transactionMode: .prospectiveAutomatic),
			configuration: .init(model: .provider(provider), prewarmsSession: true, toolScope: .full))
		try await assistant.prepare()
		let session = try #require(provider.sessions.first)
		let registration = try #require(provider.configurations.first)
		#expect(registration.tools.map(\.name) == ["resolve", "describe", "read", "write"])
		#expect(!registration.instructions.contains("private-live-value"))
		#expect(!registration.instructions.contains("user-specific-name"))
		#expect(session.inputs.isEmpty && document.commits == 0)
		#expect(!assistant.audit().events.contains { $0.kind == .toolRequest || $0.kind == .actorRequest })
		try await assistant.send("First prompt")
		#expect(provider.registrationMeasurements == 1)
		#expect(provider.sessions.count == 1 && session.prewarms == 1 && session.exchanges == 1)
	}

	@Test func initialWarmDoesNotAuthorizeAChangedHostOrOversizedPrompt() async throws {
		let document = Document()
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 20
		let assistant = SBJAssistant(host: SBJAIHost(read: { document.connected ? document.read() : nil }, transactionMode: .prospectiveAutomatic),
			configuration: .init(model: .provider(provider), prewarmsSession: true, toolScope: .full))
		try await assistant.prepare()
		let warm = try #require(provider.sessions.first)
		document.connected = false
		try await assistant.send("Host no longer connected")
		#expect(warm.inputs.isEmpty)
		#expect(provider.sessions.count == 2)
		#expect(provider.configurations.last?.tools.map(\.name) == ["resolve", "describe"])

		let budgetProvider = ControlledProvider()
		budgetProvider.structuralToolsEnabled = true
		budgetProvider.measuredRegistrationTokens = 500
		budgetProvider.measuredTextTokens = 20
		let budgetAssistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
			configuration: .init(model: .provider(budgetProvider), prewarmsSession: true))
		try await budgetAssistant.prepare()
		budgetProvider.measuredTextTokens = 4_000
		await #expect(throws: SBJAIError.contextLimit) { try await budgetAssistant.send("Oversized measured prompt") }
		#expect(budgetProvider.sessions.count == 1)
		#expect(budgetProvider.sessions.first?.inputs.isEmpty == true)
	}

	@Test func publicTraversalConfigurationReachesLiveResolution() async throws {
		#expect(SBJAIConfiguration().traversalOrder == .ownershipFirst)
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
		let substitutions = try #require(catalog.declaration(at: [.property("substitutions")])).primaryName
		let tags = try #require(catalog.declaration(at: [.property("tags")])).primaryName
		let deep = SBJResolvedKeyPath(keys: [substitutions, tags])
		let shallow = SBJResolvedKeyPath(keys: [tags])
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let document = Document()
			document.content.substitutions = [tags: "replacement"]
			let provider = ControlledProvider()
			provider.structuralToolsEnabled = true
			provider.measuredRegistrationTokens = 500
			provider.measuredTextTokens = 20
			let expected = try SBJPathResolution(
				navigation: .init(catalog: catalog, source: .snapshot(document.content), limit: 10_000),
				limits: .standard,
				traversalOrder: order
			).resolve([tags])
			provider.callbackScript = { _, execute in
				let result = try await execute(.init(id: "resolve-tags", name: "resolve", request: .resolve(keys: [tags])))
				guard case .resolve(let evidence) = result else {
					Issue.record("Expected resolution evidence"); return .text("Unavailable")
				}
				#expect(evidence.result == expected)
				#expect(evidence.candidates.contains { $0.containsResolvedPath(deep) })
				#expect(evidence.candidates.contains { $0.containsResolvedPath(shallow) })
				let first = try #require(evidence.candidates.first)
				#expect(first.containsResolvedPath(order == .ownershipFirst ? deep : shallow))
				// The actor consumes the full-match tier from Semantics rather
				// than suppressing partials or selecting an address itself.
				let full = try await execute(.init(id: "resolve-member", name: "resolve", request: .resolve(keys: [substitutions, tags])))
				guard case .resolve(let member) = full else {
					Issue.record("Expected full match"); return .text("Unavailable")
				}
				#expect(member.candidates.contains { $0.containsResolvedPath(deep) })
				#expect(member.candidates.allSatisfy { $0.unmatchedKeys.isEmpty })
				return .text("Resolved")
			}
			let assistant = SBJAssistant(
				host: SBJAIHost(read: { document.read() }),
				configuration: SBJAIConfiguration(
					model: .provider(provider),
					knowledgeIntegration: .init(initialDisclosure: .discovery),
					traversalOrder: order
				)
			)
			try await assistant.send("Resolve the tags")
			#expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
			#expect(assistant.audit().events.contains { $0.payload.contains("Traversal order: \(order)") })
			#expect(document.commits == 0)
			#expect(assistant.pendingReview == nil)
		}
	}

	@Test func registeredConsolidatedToolStagesAndCommitsThroughHostReview() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 30
		let document = Document()
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let title = try #require(source.catalog.declarations.first { $0.path == [.property("servings")] }).primaryName
		provider.callbackScript = { _, execute in
			let result = try await execute(.init(id: "transform-1", name: "transform", request: .transform([.write(path: .init(keys: [title]), value: .signed(6))])))
			#expect(result.encodingNode.flow.contains("awaitingReview"))
			return .text("Awaiting review")
		}
		let host = SBJAIHost(read: { document.read() }, commit: { candidate, _ in
			document.content = candidate; document.revision += 1; document.commits += 1
		}, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		let assistant = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery), toolScope: .full))
		try await assistant.send("Set servings to six")
		#expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe", "read", "write", "transform"])
		let review = try #require(assistant.pendingReview)
		#expect(document.commits == 0)
		try await assistant.review(review.id, decision: .approve)
		#expect(document.commits == 1)
		#expect(document.content.servings == 6)
		#expect(assistant.pendingReview == nil)
	}

	@Test func fullCommandScopeDisclosesAndInvokesThroughExistingHandler() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 30
		let document = Document()
		var dispatches = 0
		let handler = SBJAICommandHandler(resolve: { _ in .init(id: "printer", title: "Simulated printer") },
			validate: { _ in }, authorize: { _ in true }, dispatch: { _, completion in
				dispatches += 1
				completion(.executed("Accepted"))
			}, requiresReview: { _ in false })
		let host = SBJAIHost(read: { document.read() },
			authorizeMethod: { method, effect in effect == .externalCommand && method.definition.sourceName == "requestRecipePrint" },
			commands: handler)
		let path = SBJResolvedKeyPath(keys: [])
		provider.callbackScript = { _, execute in
			let response = try await execute(.init(id: "commands", name: "describe", request: .describe(path: path)))
			guard case .describe(let description) = response else {
				Issue.record("Missing command declaration"); return .text("Unavailable")
			}
			let method = try #require(description.methods.first)
			#expect(description.methods.count == 1)
			let receipt = try await execute(.init(id: "invoke", name: "invoke",
				request: .invoke(path: path, method: method.signature, arguments: [.signed(2)])))
			#expect(receipt == .invoke(.init(path: path, outcome: .acknowledged(.executed("Accepted")))))
			return .text("Accepted")
		}
		let assistant = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider),
			knowledgeIntegration: .init(initialDisclosure: .discovery), toolScope: .full))
		try await assistant.send("Print two recipes")
		#expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe", "read", "invoke"])
		#expect(dispatches == 1 && document.commits == 0)
		#expect(assistant.pendingReview == nil)
	}

	@Test func discoveryAndDataDefinitionDoNotWrapTheInitialUserMessage() async throws {
		for disclosure in [SBJAIKnowledgeIntegration.InitialDisclosure.discovery, .vocabulary(options: .testVocabulary(aliases: true))] {
			let provider = ControlledProvider()
			provider.structuralToolsEnabled = true
			provider.measuredRegistrationTokens = 500
			provider.measuredTextTokens = 30
			let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
				configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: disclosure)))
			let prompt = "Hello"
			try await assistant.send(prompt)
			let input = try #require(provider.sessions.first?.inputs.first)
			#expect(input.messages.count == 1)
			guard case .user(let delivered)? = input.messages.first else {
				Issue.record("Expected the unwrapped user message"); continue
			}
			#expect(delivered == prompt)
			let registration = try #require(provider.configurations.first)
			#expect(registration.instructions.contains("DataDefinition") == (disclosure == .vocabulary(options: .testVocabulary(aliases: true))))
			#expect(!registration.instructions.contains("Information Source"))
		}
	}

	@Test func declarationDiscoveryDeliversMeaningForModelSynthesisWithoutRuntimeValues() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 20
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let response = source.respond(toPath: .describe(path: SBJResolvedKeyPath(keys: [])))
		guard case .describe = response else {
			Issue.record("Expected static declaration description"); return
		}
		provider.callbackScript = { _, execute in
			let evidence = try await execute(.init(id: "meaning", name: "describe", request: .describe(path: .init(keys: []))))
			#expect(evidence == response)
			#expect(!evidence.encodingNode.flow.contains("stock-001"))
			return .text("A recipe has declared ingredients and preparation information.")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
			configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("What information do you keep?")
		#expect(provider.sessions.first?.exchanges == 1)
		#expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
	}

	@Test func defaultIntegrationPrefersVocabularyWithinMeasuredResources() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 2700
		provider.measuredTextTokens = 20
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
			configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .vocabulary(options: .testVocabulary(aliases: false)))))
		try await assistant.send("Hello")
		let registration = try #require(provider.configurations.first)
		let input = try #require(provider.sessions.first?.inputs.first)
		#expect(provider.registrationMeasurements == 1)
		#expect(registration.instructions.contains("Finishing ingredient:"))
		#expect(registration.instructions.contains("DataDefinition"))
		#expect(!registration.instructions.contains("Information Source"))
		#expect(input.messages.count == 1)
		#expect(registration.tools.map(\.name) == ["resolve", "describe"])
		#expect(assistant.audit().events.contains { $0.payload.contains("effective: dataDefinition") })
	}

	@Test func runtimeDescriptionUnifiesSemanticMembers() async throws {
		let document = Document()
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 20
		let names = document.content.ingredients.map(\.name)
		provider.callbackScript = { _, execute in
			for (index, entry) in [([], ["Servings", "Ingredients"]), (["Ingredients"], names), (["Pantry By Key"], ["reserve"])].enumerated() {
				let response = try await execute(.init(id: "describe-\(index)", name: "describe", request: .describe(path: .init(keys: entry.0))))
				guard case .describe(let description) = response else { throw SBJAIError.unexpectedModelOutput }
				#expect(description.complete)
				#expect(Set(entry.1).isSubset(of: Set(description.children)))
				guard case .object(let fields) = response.encodingNode, case .array(let members)? = fields["members"] else { throw SBJAIError.unexpectedModelOutput }
				#expect(fields["path"] == .array(entry.0.map { .string($0) }))
				#expect(fields["complete"] == .boolean(true))
				#expect(members == description.children.map { .string($0) })
				for name in entry.1 {
					#expect(members.contains(.string(name)))
				}
			}
			return .text("Members discovered")
		}
		let subject = SBJAssistant(host: SBJAIHost(read: { document.read() }), configuration: .testFixture(model: .provider(provider), toolScope: .readOnly))
		try await subject.send("Discover semantic members")
		let registration = try #require(provider.configurations.first)
		#expect(!registration.instructions.contains("Olive oil"))
		#expect(!registration.instructions.contains("reserve:"))
	}

	@Test func nativeResolutionUsesLiveMembersAndRefinesGroupedCandidates() async throws {
		let catalog = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64).catalog
		let ingredients = try #require(catalog.declarations.first { $0.path == [.property("ingredients")] }).primaryName
		let quantity = try #require(catalog.declarations.first { $0.path == [.property("ingredients"), .member, .property("quantity")] }).primaryName
		let document = Document()
		let name = document.content.ingredients[0].name
		let target = [ingredients, name, quantity]
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredTextTokens = 20
		provider.measuredRegistrationTokens = 2000
		let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commits += 1 },
			authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		provider.callbackScript = { _, execute in
			let grouped = try await execute(.init(id: "step-1", name: "resolve", request: .resolve(keys: [ingredients, "unrecognized member", quantity])))
			#expect(grouped.encodingNode.flow.contains("unrecognized member"))
			#expect(grouped.encodingNode.flow.contains(name))
			let exact = try await execute(.init(id: "step-2", name: "resolve", request: .resolve(keys: target)))
			guard case .resolve(let result) = exact else { throw SBJAIError.unexpectedModelOutput }
			let candidate = try #require(result.candidates.first)
			#expect(candidate.path == target.map { .key($0) })
			#expect(candidate.resolved && candidate.weight == 1.0 && candidate.unmatchedKeys.isEmpty)
			let description = try await execute(.init(id: "step-3", name: "describe", request: .describe(path: .init(keys: target))))
			#expect(description.encodingNode.flow.contains(quantity))
			#expect(description.encodingNode.flow.contains("nomenclature"))
			return .text("Resolved path: " + target.joined(separator: " / "))
		}
		let responseLimit = 512
		let subject = SBJAssistant(host: host, configuration: .testFixture(
			model: .provider(provider),
			resourceLimits: .testFixture(maximumResponseTokens: responseLimit)))
		try await subject.send("Resolve a quantity.")
		let registration = try #require(provider.configurations.first)
		#expect(registration.tools.map(\.name) == ["resolve", "describe"])
		#expect(registration.instructions.contains("DataDefinition"))
		#expect(registration.maximumResponseTokens == responseLimit)
		#expect(subject.messages.last?.text.contains(name) == true)
		#expect(subject.audit().events.filter { $0.kind == .actorResponse }.count == 3)
		#expect(document.commits == 0)
	}

	@Test func qualifiedPropertyResolvesAndWritesWithoutSupplementalDiscovery() async throws {
		let document = Document()
		let ingredient = try #require(document.content.ingredients.first)
		let catalog = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64).catalog
		let collection = try #require(catalog.declarations.first { $0.path == [.property("ingredients")] }).primaryName
		let quantity = try #require(catalog.declarations.first { $0.path == [.property("ingredients"), .member, .property("quantity")] }).primaryName
		let path = SBJResolvedKeyPath(keys: [collection, ingredient.name, quantity])
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 30
		provider.callbackScript = { _, execute in
			let response = try await execute(.init(id: "resolve", name: "resolve", request: .resolve(keys: [ingredient.name, quantity])))
			guard case .resolve(let evidence) = response else { throw SBJAIError.unexpectedModelOutput }
			let candidate = try #require(evidence.candidates.first { $0.containsResolvedPath(path) })
			#expect(candidate.unmatchedKeys.isEmpty)
			#expect(evidence.unrecognizedKeys.isEmpty)
			let result = try await execute(.init(id: "write", name: "write", request: .write(path: path, value: .signed(4))))
			#expect(result.encodingNode.flow.contains("awaitingReview"))
			return .text("Awaiting review")
		}
		let host = SBJAIHost(read: { document.read() }, commit: { candidate, _ in
			document.content = candidate; document.revision += 1; document.commits += 1
		}, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		let assistant = SBJAssistant(host: host, configuration: .testFixture(
			model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery), toolScope: .full))
		try await assistant.send("Set \(ingredient.name) quantity to 4.")
		#expect(assistant.audit().events.filter { $0.kind == .actorRequest }.compactMap(\.toolName) == ["resolve", "write"])
		#expect(document.commits == 0)
		let review = try #require(assistant.pendingReview)
		try await assistant.review(review.id, decision: .approve)
		#expect(document.commits == 1)
		#expect(document.content.ingredients.first?.quantity == 4)
	}

	@Test func autonomousResolutionReturnsEvidenceInsideSingleProviderExchange() async throws {
		let document = Document()
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let ingredients = try #require(source.catalog.declarations.first { $0.path == [.property("ingredients")] }).primaryName
		let name = document.content.ingredients[0].name
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 2000
		provider.measuredTextTokens = 20
		provider.callbackScript = { _, execute in
			let first = SBJPathRequest.resolve(keys: [ingredients, name])
			let reply = try await execute(.init(id: "resolve-1", name: "resolve", request: first))
			#expect(reply.encodingNode.flow.contains(name))
			let second = SBJPathRequest.describe(path: .init(keys: [ingredients, name]))
			let description = try await execute(.init(id: "describe-1", name: "describe", request: second))
			#expect(description.encodingNode.flow.contains(name))
			#expect(description.encodingNode.flow.contains("nomenclature"))
			return .text("Resolved: " + ingredients + " / " + name)
		}
		let assistant = SBJAssistant(host: SBJAIHost(read: { document.read() }, commit: nil, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .prohibited }), configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("Resolve this ingredient.")
		#expect(provider.sessions.first?.exchanges == 1)
		#expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 2)
		#expect(assistant.messages.last?.text.contains(name) == true)
	}

	@Test func cancellationAfterToolEvidenceRejectsLateProviderCompletion() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 1000
		provider.measuredTextTokens = 1
		provider.suspendAfterCallback = true
		provider.callbackScript = { _, execute in
			let result = try await execute(.init(id: "resolve", name: "resolve", request: .resolve(keys: ["Servings"])))
			#expect(result.encodingNode.flow.contains("candidates"))
			return .text("Late response")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
			model: .provider(provider)))
		let stream = assistant.events()
		let manager = SBJAssistantViewModel(
			assistant: assistant,
			options: .init(hasSpeechToggle: false, hasMicrophoneToggle: false, hasDiagnostics: true,
				hasShareDialog: true, hasFeedbackDialog: true, simpleCommands: true,
				hasResetButton: true, allowsTextInput: true, hasSearch: false),
			vocabulary: .init(overrides: [:]), speechInput: nil, speechOutput: nil, displayError: { $0 })
		let pending = Task { try await assistant.send("Resolve servings") }
		defer { provider.sessions.forEach { $0.resumeResponse() } }
		try await waitForTestCondition("provider response is suspended", attempts: 200) {
			provider.sessions.first?.isResponding == true
		}
		let old = try #require(provider.sessions.first)
		try #require(old.isResponding)
		#expect(assistant.progress == .waitingForModel)
		#expect(manager.progressTitle == manager.vocabulary.waitingForModel.title)
		assistant.cancel()
		await #expect(throws: CancellationError.self) { try await pending.value }
		#expect(old.isResponding)
		#expect(assistant.progress == nil)
		var iterator = stream.makeAsyncIterator()
		var phases: [SBJAssistantProgress] = []
		var communicated = false
		while let event = await iterator.next() {
			if case .progressChanged(let phase?) = event { phases.append(phase) }
			if case .activityChanged(.communicating) = event { communicated = true }
			if case .activityChanged(.idle) = event, communicated { break }
		}
		#expect(phases.suffix(3).elementsEqual([.resolving, .returningEvidence, .waitingForModel]))
		let progressEvents = assistant.audit().events.filter { $0.kind == .progress }
		#expect(progressEvents.compactMap(\.progress) == phases)
		#expect(progressEvents.allSatisfy { $0.turnID != nil })
		let lastProgress = try #require(progressEvents.last)
		#expect(manager.vocabulary.auditPayload(lastProgress) == manager.vocabulary.waitingForModel.title)
		#expect(assistant.audit().events.contains { $0.kind == .encodedEvidence })
		#expect(assistant.audit().events.contains { $0.kind == .providerLifecycle && $0.payload == "Controlled tool callback entered." })
		#expect(assistant.audit().events.contains { $0.kind == .providerLifecycle && $0.payload == "Controlled tool callback returned." })
		provider.callbackScript = nil
		provider.suspendAfterCallback = false
		try await assistant.send("Replacement")
		old.resumeResponse()
		await Task.yield()
		#expect(assistant.messages.last?.text == "Response 1")
		#expect(assistant.progress == nil)
		#expect(!assistant.messages.contains { $0.text == "Late response" })
	}

	@Test func nativeCallbacksCanExceedFormerHardcodedExchangeLimit() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 1000
		provider.measuredTextTokens = 1
		provider.callbackScript = { _, execute in
			for index in 1...18 {
				_ = try await execute(.init(id: "call-\(index)", name: "resolve", request: .resolve(keys: ["unknown-\(index)"])))
			}
			return .text("Completed")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
			model: .provider(provider), resourceLimits: .testFixture(maximumToolCalls: 18)))
		try await assistant.send("Resolve")
		#expect(provider.sessions.first?.exchanges == 1)
		#expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 18)
		#expect(assistant.messages.last?.text == "Completed")
	}

	@Test func concurrentNativeCallbacksBothReturnEvidence() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 1
		provider.callbackScript = { _, execute in
			async let first = execute(.init(id: "parallel-one", name: "resolve", request: .resolve(keys: ["Servings"])))
			async let second = execute(.init(id: "parallel-two", name: "describe", request: .describe(path: .init(keys: []))))
			let (resolved, described) = try await (first, second)
			guard case .resolve = resolved, case .describe = described else {
				Issue.record("Expected both native callbacks to receive their own typed evidence")
				return .text("Unexpected evidence")
			}
			return .text("Both completed")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
			configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("Resolve servings and describe the root")
		#expect(provider.sessions.first?.exchanges == 1)
		#expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 2)
		#expect(assistant.messages.last?.text == "Both completed")
	}

	@Test(.timeLimit(.minutes(1)), arguments: [false, true])
	func queuedCallbackCancellationNeverDispatchesToActor(invalidateTurn: Bool) async throws {
		// Test the actual execution critical section directly. No artificial
		// inference token measurement is needed to suspend a native callback.
		let gate = SBJExecutionGate(isCurrent: { true })
		try await gate.acquire()
		var actorRequests = 0
		var secondStarted = false
		let second = Task { @MainActor in
			secondStarted = true
			try await gate.acquire()
			defer { gate.release() }
			try gate.checkActive()
			actorRequests += 1
		}
		for _ in 0..<1000 {
			if secondStarted { break }
			await Task.yield()
		}
		#expect(secondStarted)
		if invalidateTurn { gate.finish() }
		else { second.cancel() }
		await #expect(throws: CancellationError.self) { try await second.value }
		#expect(actorRequests == 0)
		gate.release()
		if invalidateTurn {
			await #expect(throws: CancellationError.self) { try await gate.acquire() }
		} else {
			try await gate.acquire()
			try gate.checkActive()
			actorRequests += 1
			gate.release()
			#expect(actorRequests == 1)
		}
		gate.finish()
	}

	@Test func toolLimitRequestsSynthesisBeforeAnotherInvocation() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.callbackScript = { _, execute in
			_ = try await execute(.init(id: "one", name: "resolve", request: .resolve(keys: ["Servings"])))
			#expect(provider.sessions.first?.synthesisRequests == 1)
			return .text("Synthesized")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self),
			configuration: .testFixture(model: .provider(provider), resourceLimits: .testFixture(maximumToolCalls: 1)))
		try await assistant.send("Resolve")
		#expect(assistant.messages.last?.text == "Synthesized")
		#expect(provider.sessions.first?.exchanges == 1)
	}

	@Test func repeatedEvidenceRequestsSynthesisWithoutDiscardingEvidence() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.callbackScript = { _, execute in
			let first = try await execute(.init(id: "one", name: "resolve", request: .resolve(keys: ["Servings"])))
			#expect(provider.sessions.first?.synthesisRequests == 0)
			let second = try await execute(.init(id: "two", name: "resolve", request: .resolve(keys: ["Servings"])))
			#expect(first == second)
			#expect(provider.sessions.first?.synthesisRequests == 1)
			return .text("Synthesized")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(model: .provider(provider)))
		try await assistant.send("Resolve")
		#expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 2)
	}

	@Test func configuredToolLimitBoundsNativeCallbacks() async throws {
		let document = Document()
		do {
			let provider = ControlledProvider()
			provider.structuralToolsEnabled = true
			provider.measuredRegistrationTokens = 1000
			provider.measuredTextTokens = 1
			let first = SBJAIToolCall(id: "one", name: "resolve", request: .resolve(keys: ["Servings"]))
			let second = SBJAIToolCall(id: "two", name: "resolve", request: .resolve(keys: ["Ingredients"]))
			provider.callbackScript = { _, execute in
				_ = try await execute(first)
				_ = try await execute(second)
				return .text("Unexpected")
			}
			let assistant = SBJAssistant(host: SBJAIHost(read: { document.read() }, commit: nil, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .prohibited }), configuration: .testFixture(
				model: .provider(provider), resourceLimits: .testFixture(maximumToolCalls: 1)))
			await #expect(throws: SBJAIError.communicationLimit) { try await assistant.send("Resolve") }
			#expect(assistant.audit().events.filter { $0.kind == .actorResponse }.count == 1)
			let events = assistant.audit().events
			let rejection = try #require(events.first { $0.kind == .toolRejection && $0.payload.contains("Tool call limit reached") })
			#expect(rejection.payload.contains("Call ID: two"))
			#expect(rejection.exchangeID != nil)
			#expect(!events.contains { $0.exchangeID == rejection.exchangeID && $0.kind == .actorRequest })
		}
	}

	@Test func configuredArgumentByteLimitGatesBeforeActorDispatch() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 1000
		provider.measuredTextTokens = 1
		let call = SBJAIToolCall(id: "large", name: "resolve", request: .resolve(keys: ["Servings"]))
		provider.callbackScript = { _, execute in
			_ = try await execute(call)
			return .text("Unexpected")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
			model: .provider(provider), resourceLimits: .testFixture(maximumArgumentBytes: 4)))
		await #expect(throws: SBJAIError.communicationLimit) { try await assistant.send("Resolve") }
		let events = assistant.audit().events
		#expect(events.filter { $0.kind == .actorRequest }.isEmpty)
		let rejection = try #require(events.first { $0.kind == .toolRejection })
		#expect(rejection.payload.contains("Argument byte limit"))
		#expect(rejection.payload.contains("Call ID: large"))
		#expect(rejection.exchangeID != nil)
	}

	@Test func duplicateCallIsAuditedWithoutRedispatch() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 30
		provider.callbackScript = { _, execute in
			let call = SBJAIToolCall(id: "duplicate", name: "resolve", request: .resolve(keys: ["Servings"]))
			_ = try await execute(call)
			_ = try await execute(call)
			return .text("Unexpected")
		}
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(
			model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery)))
		await #expect(throws: SBJAIError.communicationLimit) { try await assistant.send("Resolve") }
		let events = assistant.audit().events
		#expect(events.filter { $0.kind == .actorRequest }.count == 1)
		let rejection = try #require(events.first { $0.kind == .toolRejection })
		#expect(rejection.payload.contains("Duplicate call ID"))
		#expect(!events.contains { $0.exchangeID == rejection.exchangeID && $0.kind == .actorRequest })
	}

	@Test func receiptRetainedWhenEvidenceCannotBeDelivered() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 30
		let document = Document()
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let title = try #require(source.catalog.declarations.first { $0.path == [.property("servings")] }).primaryName
		provider.callbackScript = { _, execute in
			_ = try await execute(.init(id: "write", name: "write", request: .write(path: .init(keys: [title]), value: .signed(6))))
			return .text("Unexpected")
		}
		let host = SBJAIHost(read: { document.read() }, commit: { candidate, _ in
			document.content = candidate; document.revision += 1; document.commits += 1
		}, authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		let assistant = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider),
			knowledgeIntegration: .init(initialDisclosure: .discovery), toolScope: .full,
			resourceLimits: .testFixture(maximumEvidenceBytes: 1)))
		await #expect(throws: SBJAIError.executionEvidenceLimit) { try await assistant.send("Set servings to six") }
		let events = assistant.audit().events
		let receipt = try #require(events.first { $0.kind == .execution })
		#expect(receipt.exchangeID != nil)
		#expect(events.contains { $0.exchangeID == receipt.exchangeID && $0.kind == .resourceLimit && $0.payload.contains("Execution receipt retained in audit") })
		#expect(!events.contains { $0.exchangeID == receipt.exchangeID && $0.kind == .encodedEvidence })
		#expect(document.commits == 0)
		#expect(assistant.pendingReview == nil)
	}

	@Test func resolutionScopeRejectsUnregisteredReadEvenWithLiveEditableHost() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 2000
		provider.measuredTextTokens = 20
		let document = Document()
		let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commits += 1 },
			authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		provider.callbackScript = { _, execute in
			let evidence = try await execute(.init(id: "forbidden", name: "read", request: .read(path: .init(keys: []))))
			#expect(evidence.encodingNode.flow.contains("unauthorized"))
			return .text("Not available")
		}
		let subject = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider)))
		try await subject.send("Read the document")
		#expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
		#expect(subject.audit().events.filter { $0.kind == .actorRequest }.isEmpty)
		#expect(document.commits == 0)
	}

	@Test func toolScopeAndResponseLimitAreExplicitProviderConfiguration() async throws {
		let document = Document()
		let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commits += 1 },
			authorizeMethod: { _, _ in false }, commands: nil, mutationAuthorization: { _ in .review })
		for (scope, expected) in [
			(SBJAIToolScope.resolution, ["resolve", "describe"]),
			(.readOnly, ["resolve", "describe", "read"]),
			(.full, ["resolve", "describe", "read", "write", "transform"])
		] {
			let provider = ControlledProvider()
			provider.structuralToolsEnabled = true
			provider.measuredRegistrationTokens = 2000
			provider.measuredTextTokens = 20
			let subject = SBJAssistant(host: host, configuration: .testFixture(
				model: .provider(provider), toolScope: scope,
				resourceLimits: .testFixture(maximumResponseTokens: 321)
			))
			try await subject.send("Hello")
			#expect(provider.configurations.first?.tools.map(\.name) == expected)
			#expect(provider.configurations.first?.maximumResponseTokens == 321)
		}
	}

	@Test func staticPathSessionDoesNotAdvertiseReadOrTransform() async throws {
		let provider = ControlledProvider()
		provider.structuralToolsEnabled = true
		provider.measuredRegistrationTokens = 500
		provider.measuredTextTokens = 30
		let assistant = SBJAssistant(host: SBJAIHost(type: SBJStructureSampleModel.self), configuration: .testFixture(model: .provider(provider), knowledgeIntegration: .init(initialDisclosure: .discovery)))
		try await assistant.send("Hello")
		#expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe"])
	}
}
#endif
