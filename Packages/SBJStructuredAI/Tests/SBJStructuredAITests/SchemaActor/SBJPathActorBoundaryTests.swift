#if DEBUG
import SBJStructuredSemantics
import SBJStructure
import Testing
@testable import SBJStructuredAI

@MainActor
@Suite("Ordered-path actor boundary")
struct SBJPathActorBoundaryTests {
	@Test func staticResolveDoesNotAccessHostAndTypeOnlyRejectsRuntimeOperations() async throws {
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let actor = SBJRuntimeSchemaActor(source: source, host: SBJAIHost(type: SBJStructureSampleModel.self))
		let title = try #require(source.catalog.declarations.first { $0.path == [.property("servings")] }).primaryName
		let path = SBJResolvedKeyPath(keys: [title])
		let request = SBJPathRequest.resolve(keys: [title.lowercased()])
		guard case .resolve(let result) = source.respond(toPath: request) else {
			Issue.record("Expected static resolution"); return
		}
		#expect(result.candidates.contains { $0.containsResolvedPath(path) })
		#expect(await actor.respond(toPath: request) == .resolve(result))
		for request in [SBJPathRequest.read(path: path), .write(path: path, value: .signed(6))] {
			let failure = SBJPathResponse.failure(.init(path: path, reason: .unsupportedOperation))
			#expect(source.respond(toPath: request) == failure)
			#expect(await actor.respond(toPath: request) == failure)
		}
		#expect(actor.pendingReview == nil)
	}
	@Test func configuredStaticResolveDelegatesToTheSameSemanticResult() async throws {
		let type = SBJStructureSampleModel.self
		for order in [SBJTraversalOrder.ownershipFirst, .siblingFirst] {
			let source = SBJSchemaActor(type: type, options: .all, maximumDepth: 64, traversalOrder: order)
			let navigation = SBJPathNavigation(catalog: source.catalog, source: .declarations, limit: 10_000)
			let keys = ["Name"]
			let expected = try SBJPathResolution(navigation: navigation, limits: .standard, traversalOrder: order).resolve(keys)
			let actor = SBJRuntimeSchemaActor(source: source, host: SBJAIHost(type: type))
			let response = await actor.respond(toPath: .resolve(keys: keys))
			guard case .resolve(let evidence) = response else {
				Issue.record("Expected declaration resolution"); continue
			}
			#expect(evidence.result == expected)
			#expect(response == source.respond(toPath: .resolve(keys: keys)))
		}
	}

	@Test func describeUsesOneSnapshotAndNeverCommits() async throws {
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let state = AccessState()
		let recipe = SBJStructureSampleModel()
		let host = SBJAIHost<SBJStructureSampleModel>(read: {
			state.reads += 1
			return .init(id: "recipe", revision: 1, content: recipe, isolation: .valueSemantic, allowsEditing: true)
		}, commit: { _, _ in state.commits += 1 }, authorizeMethod: { _, _ in true })
		let actor = SBJRuntimeSchemaActor(source: source, host: host)
		let declaration = try #require(source.catalog.declarations.first { $0.path == [.property("ingredients")] })
		let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
		guard case .describe(let staticDescription) = source.respond(toPath: .describe(path: path)) else {
			Issue.record("Expected static description"); return
		}
		#expect(!staticDescription.complete)
		#expect(staticDescription.children.isEmpty)
		#expect(state.reads == 0)
		guard case .describe(let liveDescription) = await actor.respond(toPath: .describe(path: path)) else {
			Issue.record("Expected current member names"); return
		}
		#expect(liveDescription.children == recipe.ingredients.map(\.name))
		#expect(liveDescription.complete)
		#expect(state.reads == 1)
		#expect(state.commits == 0)
		#expect(actor.pendingReview == nil)
		let typeOnly = SBJRuntimeSchemaActor(source: source, host: SBJAIHost(type: SBJStructureSampleModel.self))
		#expect(await typeOnly.respond(toPath: .describe(path: path)) == .describe(staticDescription))
		let unavailable = SBJRuntimeSchemaActor(source: source, host: SBJAIHost<SBJStructureSampleModel>(read: { nil }))
		#expect(await unavailable.respond(toPath: .describe(path: path)) == .failure(.init(path: path, reason: .unavailable)))
	}

	@MainActor private final class AccessState {
		var reads = 0
		var commits = 0
	}
}
#endif
