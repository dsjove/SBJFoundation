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
        let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(model), limit: 100)
        let path = SBJResolvedKeyPath(keys: [declaration.primaryName])
        var budget = SBJRuntimeEvidenceBudget(nodes: 1000, bytes: 100000)
        let missing = try navigation.project(path, information: [.summary, .value, .possessions], budget: &budget)
        #expect(missing.value == .unavailable)
        #expect(missing.possessions?.isEmpty == true)
        model.ovenTemperature.observedTemperature = 160
        let present = try navigation.project(path, information: [.summary, .value], budget: &budget)
        #expect(present.value == .value(.number(160)))
        #expect(model.ovenTemperature.requestCount == 0)
    }
}
