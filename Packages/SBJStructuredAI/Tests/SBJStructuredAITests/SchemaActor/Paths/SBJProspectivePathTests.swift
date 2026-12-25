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
        #expect(missing.evidence?.projectionUnavailable == true)
        guard case .failure = await actor.respond(toPath: .write(path: path, value: .number(300))) else { Issue.record("Expected constraint rejection"); return }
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
            let result = try await execute(.init(id: "write-oven", name: "write", request: .write(path: path, value: .number(220))))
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
