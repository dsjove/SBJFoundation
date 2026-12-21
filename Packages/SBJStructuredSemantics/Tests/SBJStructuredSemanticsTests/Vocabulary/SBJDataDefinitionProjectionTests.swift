#if DEBUG
import SBJStructure
import Testing
@testable import SBJStructuredSemantics

struct SBJDataDefinitionProjectionTests {
    private func entries(_ definition: SBJProjectedDataDefinition) -> [SBJProjectedDataDefinition.Entry] {
        func descend(_ entry: SBJProjectedDataDefinition.Entry) -> [SBJProjectedDataDefinition.Entry] {
            [entry] + entry.children.flatMap(descend)
        }
        return definition.entries.flatMap(descend)
    }

    @Test func projectionUsesDeclaredVocabularyWithoutRuntimeMembers() throws {
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64, branch: [])
        let flat = catalog.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: false, enumValues: false))
        let terms = entries(flat).filter { !$0.isStructuralSlot }
        #expect(flat.termCount == Set(terms.map(\.title)).count)
        let garnish = try #require(terms.first { $0.title == "Finishing ingredient" })
        #expect(garnish.aliases == ["Garnish", "Topping"])
        #expect(!terms.contains { ["stock-001", "reserve", "Olive oil", "Element"].contains($0.title) })
        #expect(garnish.summary == nil && garnish.description == nil)
        let namesOnly = entries(catalog.dataDefinition(options: .init(aliases: false, summary: false, description: false, structural: false, enumValues: false))).filter { !$0.isStructuralSlot }
        #expect(Set(namesOnly.map(\.title)) == Set(terms.map(\.title)))
        #expect(namesOnly.allSatisfy { $0.aliases.isEmpty })
        let summaries = entries(catalog.dataDefinition(options: .init(aliases: false, summary: true, description: false, structural: false, enumValues: false)))
        #expect(summaries.contains { $0.summary == "The number of portions the recipe is intended to make." })
        #expect(summaries.allSatisfy { $0.aliases.isEmpty && $0.description == nil })
        let details = entries(catalog.dataDefinition(options: .init(aliases: false, summary: false, description: true, structural: false, enumValues: false)))
        #expect(details.contains { $0.description == "The recipe makes between 1 and 24 portions." })
        #expect(details.allSatisfy { $0.summary == nil })
    }

    @Test func enumVocabularyIsOptInButPayloadFieldsRemain() {
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64, branch: [])
        for structural in [false, true] {
            let omitted = entries(catalog.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: structural))).map(\.title)
            let included = entries(catalog.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: structural, enumValues: true))).map(\.title)
            #expect(!omitted.contains("Breakfast"))
            #expect(included.contains("Breakfast"))
            #expect(!omitted.contains("Oven settings"))
            #expect(included.contains("Oven settings"))
            #expect(omitted.contains("Explanation") && included.contains("Explanation"))
        }
    }
}
#endif

#if DEBUG
extension SBJDataDefinitionProjectionTests {
    private func termEntry(_ title: String, aliases: [String], summary: String?, description: String?, children: [SBJProjectedDataDefinition.Entry], slot: Bool) -> SBJProjectedDataDefinition.Entry {
        .init(title: title, aliases: aliases, summary: summary, description: description, children: children, isStructuralSlot: slot)
    }

    @Test func flatTerminologyConsolidatesAliasesWithoutChangingHierarchy() throws {
        let a = termEntry("Ingredient", aliases: ["Component", "Food"], summary: nil, description: nil, children: [], slot: false)
        let b = termEntry("Ingredient", aliases: ["Food", "Item"], summary: nil, description: nil, children: [], slot: false)
        let slot = termEntry("Element", aliases: [], summary: nil, description: nil, children: [b], slot: true)
        let root = termEntry("Recipe", aliases: [], summary: nil, description: nil, children: [a, slot], slot: false)
        let projection = SBJProjectedDataDefinition(entries: [root], options: .init(aliases: true, summary: false, description: false, structural: false, enumValues: false), isCatalogTruncated: true)
        #expect(projection.terminology.map(\.title) == ["Ingredient", "Recipe"])
        let term = try #require(projection.terminology.first)
        #expect(term.commonAliases == ["Component", "Food", "Item"])
        #expect(term.definitions.isEmpty)
        #expect(projection.entries.first?.children.count == 2)
        #expect(projection.isCatalogTruncated)
    }

    @Test func conflictingMeaningsKeepUnattributedAliasesSeparate() throws {
        let a = termEntry("Weight", aliases: ["Mass"], summary: "Before cooking", description: nil, children: [], slot: false)
        let b = termEntry("Weight", aliases: ["Raw mass"], summary: "Before cooking", description: "Measured raw", children: [], slot: false)
        let c = termEntry("Weight", aliases: ["Cooked mass"], summary: "After cooking", description: nil, children: [], slot: false)
        let d = termEntry("Weight", aliases: ["Amount"], summary: nil, description: nil, children: [], slot: false)
        let projection = SBJProjectedDataDefinition(entries: [a, b, c, d], options: .init(aliases: true, summary: true, description: true, structural: false, enumValues: false), isCatalogTruncated: false)
        let term = try #require(projection.terminology.first)
        #expect(term.commonAliases == ["Amount"])
        #expect(term.definitions.count == 2)
        #expect(term.definitions.first?.aliases == ["Mass", "Raw mass"])
        #expect(term.definitions.first?.description == "Measured raw")
        #expect(term.definitions.last?.aliases == ["Cooked mass"])
    }

    @Test func incompleteMeaningDoesNotBridgeConflictingDefinitions() throws {
        let a = termEntry("Weight", aliases: ["Raw"], summary: "Before cooking", description: "Measured", children: [], slot: false)
        let b = termEntry("Weight", aliases: ["Mass"], summary: nil, description: "Measured", children: [], slot: false)
        let c = termEntry("Weight", aliases: ["Cooked"], summary: "After cooking", description: "Measured", children: [], slot: false)
        let projection = SBJProjectedDataDefinition(entries: [a, b, c], options: .init(aliases: true, summary: true, description: true, structural: false, enumValues: false), isCatalogTruncated: false)
        let term = try #require(projection.terminology.first)
        #expect(term.definitions.count == 3)
        #expect(term.definitions[1].summary == nil)
        #expect(term.definitions[1].aliases == ["Mass"])
    }

    @Test func sharedRecipeFlatProjectionRetainsDeclaredTerminology() throws {
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64, branch: [])
        let projection = catalog.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: false, enumValues: false))
        #expect(projection.terminology.count == projection.termCount)
        let garnish = try #require(projection.terminology.first { $0.title == "Finishing ingredient" })
        #expect(garnish.commonAliases == ["Garnish", "Topping"])
        #expect(!projection.terminology.contains { ["stock-001", "reserve", "Olive oil", "Element"].contains($0.title) })
    }
}
#endif
