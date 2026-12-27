import SBJStructure
import Testing
@testable import SBJStructuredSemantics

struct SBJSemanticOverlayTests {
    @Test func liveCookingProjection() throws {
        let model = SBJStructureSampleLiveCooking()
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleLiveCooking.self)
        let declaration = try #require(catalog.declaration(at: [.property("ovenTemperature")]))
        let overlay = try #require(declaration.propertyOverlay)
        #expect(ObjectIdentifier(overlay.valueType) == ObjectIdentifier(Double.self))
        #expect(overlay.readSource == "observedTemperature")
        #expect(overlay.writeSource == "targetTemperature")
        #expect(declaration.supportsProjectedAssignment)
		#expect(declaration.hasValue && declaration.hasChildren && !declaration.isAtomic)
        let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(model), limit: 100)
        let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
        var budget = SBJRuntimeEvidenceBudget(nodes: 1000, bytes: 100000)
        let missing = try navigation.project(path, information: [.summary, .value, .possessions], budget: &budget)
        #expect(missing.value == .unavailable)
        #expect(missing.hasValue && missing.hasChildren && !missing.isAtomic)
		#expect(missing.possessionsComplete == true)
		let control = try #require(catalog.declaration(at: declaration.path + [.property("targetTemperature")]))
		let child = try #require(missing.possessions?.first { $0.name == control.primaryName })
		let address = try #require(child.address)
		#expect(try navigation.locate(address).occurrence?.value as? Double == 180)
		let described = try navigation.describe(path)
		#expect(described.hasValue && described.hasChildren && described.children.contains(control.primaryName))
		#expect(described.valueTypeName == String(describing: Double.self))
		let resolution = try SBJPathResolution(navigation: navigation, limits: .standard).resolve([declaration.primaryName, control.primaryName])
		#expect(resolution.searchComplete)
		#expect(resolution.candidates.contains { $0.containsResolvedPath(address) })
        model.ovenTemperature.observedTemperature = 160
        let present = try navigation.project(path, information: [.summary, .value], budget: &budget)
        #expect(present.value == .value(.number(160)))
		#expect(present.possessions == nil)
		let occurrence = try #require(navigation.locate(path).occurrence)
		let compact = try occurrence.read(declaration: declaration, scope: .atomic, options: .all, budget: &budget)
		#expect(compact.value == .number(160))
		#expect(compact.hasValue && compact.hasChildren && !compact.isAtomic)
		let root = try navigation.project(.init(keys: []), information: [.value, .possessions], maximumDepth: 1, budget: &budget)
		#expect(root.value == .notApplicable && root.hasChildren && !root.hasValue)
        #expect(model.ovenTemperature.requestCount == 0)
    }

	@Test func prospectiveAssignmentUsesOverlayTypeWithoutFeedback() throws {
		let model = SBJStructureSampleLiveCooking()
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleLiveCooking.self,
			options: .all, maximumDepth: 64)
		let declaration = try #require(catalog.declaration(at: [.property("ovenTemperature")]))
		let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
		var revision = 1
		let version = { SBJStructuralDocumentRevision(documentID: "oven", revision: revision) }
		let transaction = SBJSemanticProspectiveTransaction(snapshot: { model },
			catalog: catalog, limit: 100, revision: { version() }, authorize: { _ in .automatic })
		let budget = SBJRuntimeEvidenceBudget(nodes: 10, bytes: 100)
		#expect(model.ovenTemperature.observedTemperature == nil)

		#expect(throws: SBJPathFailure(path: path, reason: .invalidValue(expectedType: declaration.primaryName))) {
			try transaction.stageWrite(path: path, value: .text("not a temperature"), expected: version(), valueBudget: budget)
		}
		#expect(model.ovenTemperature.requestCount == 0)

		model.ovenTemperature.available = false
		revision += 1
		#expect(throws: (any Error).self) {
			try transaction.stageWrite(path: path, value: .text("200"), expected: version(), valueBudget: budget)
		}
		#expect(model.ovenTemperature.requestCount == 0)

		model.ovenTemperature.available = true
		revision += 1
		let result = try transaction.stageWrite(path: path, value: .text("200"), expected: version(), valueBudget: budget)
		guard case .applied = result else { Issue.record("Expected application"); return }
		#expect(model.ovenTemperature.targetTemperature == 200)
		#expect(model.ovenTemperature.requestCount == 1)
		#expect(model.ovenTemperature.observedTemperature == nil)
	}

}
