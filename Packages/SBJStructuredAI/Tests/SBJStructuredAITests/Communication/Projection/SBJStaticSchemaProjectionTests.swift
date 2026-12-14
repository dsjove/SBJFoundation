#if DEBUG
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Static schema disclosure")
struct SBJStaticSchemaProjectionTests {
    private let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)

    @Test func breadthAndNomenclatureAreIndependent() throws {
        let projector = SBJStaticSchemaProjection(source: source)
        let discovery = try projector.project(schema: .discovery, nomenclature: .complete)
        #expect(discovery.declarations.isEmpty)
        let outline = try projector.project(schema: .outline(depth: 1), nomenclature: .complete)
        let catalog = try projector.project(schema: .catalog, nomenclature: .essential)
        let complete = try projector.project(schema: .complete, nomenclature: .onDemand)
        #expect(outline.declarations.count < catalog.declarations.count)
        #expect(catalog.declarations.map(\.id) == complete.declarations.map(\.id))
        let ids = Set(catalog.declarations.map(\.id))
        #expect(Set(outline.declarations.map(\.id)).isSubset(of: ids))
        let outlineItems = try #require(outline.declarations.first { $0.path == [.property("ingredients")] })
        #expect(outlineItems.children.isEmpty)
        #expect(outlineItems.hasUndisclosedChildren)
        let catalogItems = try #require(catalog.declarations.first { $0.id == outlineItems.id })
        #expect(!catalogItems.children.isEmpty)
        #expect(!catalogItems.hasUndisclosedChildren)
        #expect(catalog.declarations.allSatisfy { $0.details == nil })
        #expect(complete.declarations.allSatisfy { $0.details != nil && $0.nomenclature == nil })
        let rank = try #require(catalog.declarations.first { $0.path == [.property("servings")] })
        let full = try #require(outline.declarations.first { $0.id == rank.id })
        #expect(rank.nomenclature?.title == full.nomenclature?.title)
        #expect(rank.nomenclature?.aliases == full.nomenclature?.aliases)
        let essentialGarnish = try #require(catalog.declarations.first { $0.path == [.property("garnish")] })
        let completeGarnish = try #require(outline.declarations.first { $0.id == essentialGarnish.id })
        #expect(essentialGarnish.nomenclature?.aliases == completeGarnish.nomenclature?.aliases)
        #expect(essentialGarnish.nomenclature?.aliases.isEmpty == false)
        #expect(rank.nomenclature?.summary == nil && rank.nomenclature?.details == nil)
        #expect(full.nomenclature?.summary != nil && full.nomenclature?.details != nil)
        // Omitted metadata can still be obtained from the same authoritative source.
        let request = SBJSchemaRequest.discovery(.inspect(.init(address: .identifier(rank.id), facets: [.nomenclature, .constraints])))
        guard case .discovery(.inspection(let inspected)) = source.respond(to: request) else {
            Issue.record("Projected declaration ID could not be inspected"); return
        }
        #expect(inspected.declaration.nomenclature == full.nomenclature)
        #expect(!inspected.declaration.constraints.isEmpty)
    }

    @Test func onDemandProjectionPhysicallyOmitsUnrequestedNomenclatureAndConstraints() throws {
        let projector = SBJStaticSchemaProjection(source: source)
        let address = SBJDeclarationAddress.path([.property("servings")])
        guard case .discovery(.inspection(let record)) = source.respond(to: .discovery(.inspect(.init(address: address, facets: [.structure])))) else {
            Issue.record("Expected static inspection"); return
        }
        let projected = try projector.project(record: record, nomenclature: .complete)
        #expect(projected.nomenclature == nil)
        #expect(projected.details?.constraints == nil)
        #expect(projected.methods.isEmpty)
        guard case .discovery(.inspection(let richer)) = source.respond(to: .discovery(.inspect(.init(address: address, facets: [.structure, .nomenclature, .constraints])))) else {
            Issue.record("Expected richer static inspection"); return
        }
        let complete = try projector.project(record: richer, nomenclature: .complete)
        #expect(complete.id == projected.id)
        #expect(complete.nomenclature?.summary != nil)
        #expect(complete.details?.constraints?.isEmpty == false)
        guard case .discovery(.inspection(let constraintsOnly)) = source.respond(to: .discovery(.inspect(.init(address: address, facets: [.constraints])))) else {
            Issue.record("Expected constraints inspection"); return
        }
        let constraints = try projector.project(record: constraintsOnly, nomenclature: .complete)
        #expect(constraints.id == complete.id)
        #expect(constraints.typeName == nil && constraints.kind == nil)
        #expect(constraints.details?.structure == nil)
        #expect(constraints.details?.constraints == complete.details?.constraints)
        let foreignSource = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        #expect(throws: SBJStaticProjectionError.foreignDeclaration) {
            try SBJStaticSchemaProjection(source: foreignSource).project(record: richer, nomenclature: .complete)
        }
    }

    @Test func dictionaryOutlineCountsActualDeclarationDepth() throws {
        let dictionary = SBJSchemaActor(type: [String: Int].self, options: .all, maximumDepth: 64)
        let outline = try SBJStaticSchemaProjection(source: dictionary).project(schema: .outline(depth: 1), nomenclature: .essential)
        #expect(Set(outline.declarations.map(\.path)) == Set([[], [.member, .dictionaryKey], [.member, .dictionaryValue]]))
        let root = try #require(outline.declarations.first { $0.path.isEmpty })
        #expect(root.children.count == 2)
    }

    @Test func supplementaryMethodAndParameterNomenclatureIsNotLeaked() throws {
        let projection = SBJStaticSchemaProjection(source: source)
        let essential = try projection.project(schema: .complete, nomenclature: .essential)
        let complete = try projection.project(schema: .complete, nomenclature: .complete)
        let bare = try projection.project(schema: .complete, nomenclature: .onDemand)
        let essentialMethods = try #require(essential.declarations.first { $0.path.isEmpty }).methods
        let completeMethods = try #require(complete.declarations.first { $0.path.isEmpty }).methods
        let bareMethods = try #require(bare.declarations.first { $0.path.isEmpty }).methods
        #expect(essentialMethods.map(\.identifier) == completeMethods.map(\.identifier))
        let scale = try #require(essentialMethods.first { $0.identifier.sourceName == "scaleRecipe" })
        let fullScale = try #require(completeMethods.first { $0.identifier == scale.identifier })
        #expect(scale.nomenclature?.summary == nil && scale.nomenclature?.aliases.isEmpty == false)
        #expect(fullScale.nomenclature?.summary != nil)
        let essentialParameter = try #require(scale.details?.parameters.first)
        let completeParameter = try #require(fullScale.details?.parameters.first)
        #expect(essentialParameter.nomenclature?.title == completeParameter.nomenclature?.title)
        #expect(essentialParameter.nomenclature?.summary == nil)
        #expect(completeParameter.nomenclature?.summary != nil)
        #expect(bareMethods.allSatisfy { $0.nomenclature == nil && $0.details?.parameters.allSatisfy { $0.nomenclature == nil } == true })
        let edgeSource = SBJSchemaActor(type: SBJStructureSampleEdgeModel.self, options: .all, maximumDepth: 64)
        let edgeProjection = SBJStaticSchemaProjection(source: edgeSource)
        let edgeEssential = try edgeProjection.project(schema: .complete, nomenclature: .essential)
        let edgeComplete = try edgeProjection.project(schema: .complete, nomenclature: .complete)
        let overloads = try #require(edgeEssential.declarations.first { $0.path.isEmpty }).methods
        let fullOverloads = try #require(edgeComplete.declarations.first { $0.path.isEmpty }).methods
        #expect(overloads.count == 2)
        #expect(overloads.map(\.identifier) == fullOverloads.map(\.identifier))
        #expect(overloads.allSatisfy { $0.nomenclature?.summary == nil && $0.nomenclature?.aliases.isEmpty == false })
        #expect(fullOverloads.allSatisfy { $0.nomenclature?.summary != nil })
    }

    @Test func projectionIsIndependentOfInstanceChanges() throws {
        var model = SBJStructureSampleModel()
        let beforeSource = SBJSchemaActor(type: type(of: model), options: .all, maximumDepth: 64)
        let before = try SBJStaticSchemaProjection(source: beforeSource).project(schema: .complete, nomenclature: .complete)
        model.servings = 18
        model.ingredients = [.init(name: "A private runtime name", quantity: 27)]
        model.pantryByID = ["a/private/runtime/key": .init(name: "Private pantry ingredient")]
        model.optionalGarnish = .init(name: "Another private runtime name", quantity: 6)
        model.ovenInstruction = .oven(temperature: 180, convection: false, explanation: "A private active payload")
        let afterSource = SBJSchemaActor(type: type(of: model), options: .all, maximumDepth: 64)
        let after = try SBJStaticSchemaProjection(source: afterSource).project(schema: .complete, nomenclature: .complete)
        #expect(before.declarations.map(\.path) == after.declarations.map(\.path))
        #expect(before.declarations.map(\.typeName) == after.declarations.map(\.typeName))
        #expect(before.declarations.map(\.nomenclature) == after.declarations.map(\.nomenclature))
        #expect(before.declarations.map { $0.details?.constraints } == after.declarations.map { $0.details?.constraints })
        // Namespace is deliberately scoped to each catalog, not the document.
        #expect(before.declarations.map { $0.id.ordinal } == after.declarations.map { $0.id.ordinal })
        #expect(before.declarations.first?.id.namespace != after.declarations.first?.id.namespace)
        #expect(!String(reflecting: after).contains("A private runtime name"))
        #expect(!String(reflecting: after).contains("a/private/runtime/key"))
        #expect(!String(reflecting: after).contains("A private active payload"))
        #expect(!String(reflecting: after).contains("Another private runtime name"))
        #expect(!String(reflecting: after).contains("Private pantry ingredient"))
    }

    @Test func explicitCompleteAndUnresolvedAutomaticDoNotSilentlyDowngrade() throws {
        let projector = SBJStaticSchemaProjection(source: source)
        #expect(throws: SBJStaticProjectionError.invalidOutlineDepth(0)) {
            try projector.project(schema: .outline(depth: 0), nomenclature: .essential)
        }
        #expect(throws: SBJStaticProjectionError.automaticRequiresResourcePolicy) {
            try projector.project(schema: .automatic, nomenclature: .essential)
        }
        #expect(throws: SBJStaticProjectionError.automaticRequiresResourcePolicy) {
            try projector.project(schema: .catalog, nomenclature: .automatic)
        }
        let limited = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 1)
        let limitedProjection = SBJStaticSchemaProjection(source: limited)
        let abbreviated = try limitedProjection.project(schema: .catalog, nomenclature: .essential)
        #expect(abbreviated.isCatalogTruncated)
        #expect(abbreviated.declarations.contains { $0.isTruncated && $0.hasUndisclosedChildren })
        #expect(throws: SBJStaticProjectionError.incompleteCatalog) {
            try limitedProjection.project(schema: .complete, nomenclature: .essential)
        }
    }
}

#endif
