#if DEBUG
import SBJStructure
import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@MainActor
struct SBJProspectivePathTests {
    @Test func liveOverlayPreflightAndAssignment() async throws {
        let cooking = SBJStructureSampleLiveCooking()
        let oven = cooking.ovenTemperature
        let source = SBJSchemaActor(type: SBJStructureSampleLiveCooking.self, options: .all, maximumDepth: 64)
        let host = SBJAIHost(read: {
            SBJStructuralDocument(id: "oven", revision: oven.requestCount, content: cooking)
        }, transactionMode: .prospectiveAutomatic)
        let actor = SBJRuntimeSchemaActor(source: source, host: host)
        let declaration = try #require(source.catalog.declarations.first { $0.sourceName == "ovenTemperature" })
        let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
        guard case .read(let missing) = await actor.respond(toPath: .read(path: path)) else { Issue.record("Missing read"); return }
        #expect(missing.content == .unavailable)
        let names = try #require(missing.members)
        let observedName = try #require(source.catalog.declaration(at: declaration.path + [.property("observedTemperature")])).primaryName
        let targetName = try #require(source.catalog.declaration(at: declaration.path + [.property("targetTemperature")])).primaryName
        #expect(names.contains(observedName) && names.contains(targetName))
        #expect(missing.membersComplete == true)
        #expect(await actor.respond(toPath: .write(path: path, value: .text("75 percent"))) ==
            .failure(.init(path: path, reason: .invalidValue(expectedType: "Double"))))
        #expect(oven.requestCount == 0)
        #expect(SBJPathResponse.read(missing).encodingNode == .object([
            "path": .array([.string(declaration.primaryName)]),
            "projectionUnavailable": .boolean(true),
            "members": .array(names.map(SBJEncodingNode.string)),
            "complete": .boolean(true)
        ]))
        guard case .failure = await actor.respond(toPath: .write(path: path, value: .number(300))) else { Issue.record("Expected constraint rejection"); return }
        #expect(oven.requestCount == 0)
        guard case .failure = await actor.respond(toPath: .write(path: path, value: .text("300"))) else { Issue.record("Expected constraint rejection for numeric literal"); return }
        #expect(oven.requestCount == 0)
        oven.available = false
        guard case .failure = await actor.respond(toPath: .write(path: path, value: .number(220))) else { Issue.record("Expected invariant rejection"); return }
        #expect(oven.requestCount == 0)
        oven.available = true
        #expect(await actor.respond(toPath: .write(path: path, value: .number(220))) == .write(.init(path: path, outcome: .applied)))
        #expect(oven.requestCount == 1)
        #expect(oven.targetTemperature == 220)
        #expect(actor.pendingReview == nil)
        _ = await actor.respond(toPath: .describe(path: .init(keys: [])))
        oven.observedTemperature = 160
        guard case .read(let observed) = await actor.respond(toPath: .read(path: path)) else { Issue.record("Missing feedback"); return }
        #expect(observed.content == .value(.number(160)))
        #expect(observed.members == names)
        #expect(SBJPathResponse.read(observed).encodingNode == .object([
            "path": .array([.string(declaration.primaryName)]),
            "value": .object(["kind": .string("number"), "value": .number("160.0")]),
            "members": .array(names.map(SBJEncodingNode.string)),
            "complete": .boolean(true)
        ]))
        #expect(oven.targetTemperature == 220)
        #expect(oven.requestCount == 1)
    }

	@Test(arguments: [SBJSchemaValue.number(220), .text("220")])
	func overlayResolutionIsSufficientForDirectAssignmentWithoutFeedback(_ value: SBJSchemaValue) async throws {
		let cooking = SBJStructureSampleLiveCooking()
		let oven = cooking.ovenTemperature
		let source = SBJSchemaActor(type: SBJStructureSampleLiveCooking.self, options: .all, maximumDepth: 64)
		let host = SBJAIHost(read: {
			SBJStructuralDocument(id: "oven", revision: oven.requestCount, content: cooking)
		}, transactionMode: .prospectiveAutomatic)
		let actor = SBJRuntimeSchemaActor(source: source, host: host)
		let declaration = try #require(source.catalog.declarations.first { $0.sourceName == "ovenTemperature" })
		let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
		let overlay = try #require(declaration.propertyOverlay)
		#expect(oven.observedTemperature == nil)
		let response = await actor.respond(toPath: .resolve(keys: path.keys))
		guard case .resolve(let resolution) = response,
			  case .object(let fields) = response.encodingNode,
			  case .array(let candidates)? = fields["candidates"] else { Issue.record("Expected resolution"); return }
		let index = try #require(resolution.candidates.firstIndex { $0.containsResolvedPath(path) })
		let facts = try #require(resolution.declarations[index])
		#expect(facts.hasValue && facts.hasChildren && facts.valueWritable)
		#expect(facts.valueType == String(describing: Double.self))
		#expect(facts.valueSummary == overlay.writeNomenclature?.summary)
		#expect(facts.optionalDepth == 0)
		guard case .object(let candidate) = candidates[index] else { Issue.record("Expected candidate"); return }
		#expect(candidate["hasValue"] == .boolean(true))
		#expect(candidate["hasChildren"] == nil)
		#expect(candidate["valueWritable"] == .boolean(true))
		#expect(candidate["valueType"] == .string("Double"))
		#expect(candidate["declaredType"] == nil && candidate["declaredWritable"] == nil)
		let summary = overlay.writeNomenclature?.summary
		let expectedSummary = summary.flatMap { $0.isEmpty ? nil : SBJEncodingNode.string($0) }
		#expect(candidate["valueSummary"] == expectedSummary)
		#expect(oven.requestCount == 0)
		// Resolve is the only discovery operation before the write. Both
		// native numbers and exact numeric strings reach the same setter.
		#expect(await actor.respond(toPath: .write(path: path, value: value)) == .write(.init(path: path, outcome: .applied)))
		#expect(oven.targetTemperature == 220 && oven.requestCount == 1)
		#expect(oven.observedTemperature == nil)
		#expect(actor.pendingReview == nil)
	}

	@Test func resolveAdvertisesReferenceWritableChildBehindImmutableLink() async throws {
		let cooking = SBJStructureSampleLiveCooking()
		let oven = cooking.ovenTemperature
		let source = SBJSchemaActor(type: SBJStructureSampleLiveCooking.self, options: .all, maximumDepth: 64)
		let host = SBJAIHost(read: {
			SBJStructuralDocument(id: "oven", revision: oven.requestCount, content: cooking)
		}, transactionMode: .prospectiveAutomatic)
		let actor = SBJRuntimeSchemaActor(source: source, host: host)
		let owner = try #require(source.catalog.declarations.first { $0.path == [.property("ovenTemperature")] })
		let target = try #require(source.catalog.declarations.first { $0.path == owner.path + [.property("targetTemperature")] })
		#expect(!owner.isWritable && owner.supportsProjectedAssignment)
		#expect(target.isWritable)
		let path = SBJResolvedKeyPath(keys: [owner.primaryName, target.primaryName])
		guard case .resolve(let resolution) = await actor.respond(toPath: .resolve(keys: path.keys)) else {
			Issue.record("Expected resolution"); return
		}
		let index = try #require(resolution.candidates.firstIndex { $0.containsResolvedPath(path) })
		let facts = try #require(resolution.declarations[index])
		#expect(facts.hasValue && facts.valueWritable)
		#expect(facts.valueType == String(describing: Double.self))
		#expect(oven.requestCount == 0)
		#expect(await actor.respond(toPath: .write(path: path, value: .number(220))) == .write(.init(path: path, outcome: .applied)))
		#expect(oven.targetTemperature == 220 && oven.requestCount == 1)
		#expect(actor.pendingReview == nil)
	}

	@Test func customStringScalarUsesResolveAndGenericProspectiveWrite() async throws {
		let root = SBJStructureSampleBinRoot()
		let bin = root.bin
		let source = SBJSchemaActor(type: SBJStructureSampleBinRoot.self, options: .all, maximumDepth: 16)
		let host = SBJAIHost(read: {
			SBJStructuralDocument(id: "bin", revision: bin.assignments, content: root)
		}, transactionMode: .prospectiveAutomatic)
		let actor = SBJRuntimeSchemaActor(source: source, host: host)
		let owner = try #require(source.catalog.declaration(at: [.property("bin")]))
		let path = SBJResolvedKeyPath(keys: [owner.primaryName])
		let code = try #require(SBJStructureSampleBinCode("B\n7"))
		let response = await actor.respond(toPath: .resolve(keys: path.keys))
		guard case .resolve(let resolution) = response,
			  case .object(let fields) = response.encodingNode,
			  case .array(let candidates)? = fields["candidates"] else { Issue.record("Expected resolution"); return }
		let index = try #require(resolution.candidates.firstIndex { $0.containsResolvedPath(path) })
		let facts = try #require(resolution.declarations[index])
		#expect(facts.hasValue && facts.valueWritable)
		#expect(facts.valueFormat == SBJStructureSampleBinCode.stringFormat)
		guard case .object(let candidate) = candidates[index] else { Issue.record("Expected candidate"); return }
		#expect(candidate["valueFormat"] == .string(SBJStructureSampleBinCode.stringFormat))
		#expect(bin.observed == nil && bin.assignments == 0)

		guard case .failure = await actor.respond(toPath: .write(path: path, value: .text("B 7"))) else {
			Issue.record("Malformed literal should fail"); return
		}
		#expect(bin.assignments == 0)
		bin.available = false
		guard case .failure = await actor.respond(toPath: .write(path: path, value: .text(code.description))) else {
			Issue.record("Unavailable owner should reject"); return
		}
		#expect(bin.assignments == 0)
		bin.available = true
		#expect(await actor.respond(toPath: .write(path: path, value: .text(code.description))) == .write(.init(path: path, outcome: .applied)))
		#expect(bin.control == code && bin.assignments == 1 && bin.observed == nil)
		_ = await actor.respond(toPath: .resolve(keys: path.keys))
		bin.observe(code)
		guard case .read(let result) = await actor.respond(toPath: .read(path: path)) else {
			Issue.record("Expected feedback"); return
		}
		#expect(result.content == .value(.text(code.description)))
	}

    @Test func liveModeRegistersCompactWriteAndDispatchesWithoutReview() async throws {
        let cooking = SBJStructureSampleLiveCooking()
        let oven = cooking.ovenTemperature
        let source = SBJSchemaActor(type: SBJStructureSampleLiveCooking.self, options: .all, maximumDepth: 64)
        let declaration = try #require(source.catalog.declarations.first { $0.sourceName == "ovenTemperature" })
        let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
        let provider = ControlledProvider()
        provider.structuralToolsEnabled = true
        provider.measuredRegistrationTokens = 500
        provider.measuredTextTokens = 30
        provider.callbackScript = { _, execute in
            _ = try await execute(.init(id: "resolve-oven", name: "resolve", request: .resolve(keys: [declaration.primaryName])))
            let invalid = try await execute(.init(id: "invalid-oven", name: "write", request: .write(path: path, value: .number(300))))
            guard case .failure = invalid else { Issue.record("Expected precheck rejection"); return .text("Rejected") }
            #expect(oven.requestCount == 0)
            let result = try await execute(.init(id: "write-oven", name: "write", request: .write(path: path, value: .text("220"))))
            #expect(result == .write(.init(path: path, outcome: .applied)))
            return .text("Oven setting applied; feedback not confirmed.")
        }
        let host = SBJAIHost(read: {
            SBJStructuralDocument(id: "oven", revision: oven.requestCount, content: cooking)
        }, transactionMode: .prospectiveAutomatic)
        let assistant = SBJAssistant(host: host, configuration: .testFixture(model: .provider(provider), toolScope: .full))
        try await assistant.send("Set oven temperature to 220.")
        #expect(provider.configurations.first?.tools.map(\.name) == ["resolve", "describe", "read", "write"])
        #expect(oven.requestCount == 1)
        #expect(oven.targetTemperature == 220)
        #expect(assistant.pendingReview == nil)
    }

}
#endif
