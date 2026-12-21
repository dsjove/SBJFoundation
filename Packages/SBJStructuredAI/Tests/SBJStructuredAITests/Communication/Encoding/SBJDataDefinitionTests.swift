import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Static DataDefinition encoding")
struct SBJDataDefinitionTests {
    private typealias Entry = SBJProjectedDataDefinition.Entry

    private func entry(_ title: String, aliases: [String], summary: String?, description: String?, children: [Entry], slot: Bool) -> Entry {
        .init(title: title, aliases: aliases, summary: summary, description: description, children: children, isStructuralSlot: slot)
    }

    @Test func dictionaryCombinesAliasesAndOmitsStructuralSlots() throws {
        let first = entry("Damage", aliases: ["DMG", "Harm"], summary: nil, description: nil, children: [], slot: false)
        let second = entry("Damage", aliases: ["Harm", "Injury"], summary: nil, description: nil, children: [], slot: false)
        let slot = entry("Element", aliases: [], summary: nil, description: nil, children: [second], slot: true)
        let root = entry("Character", aliases: [], summary: nil, description: nil, children: [first, slot], slot: false)
        let definition = SBJProjectedDataDefinition(entries: [root], options: .init(aliases: true, summary: false, description: false, structural: false, enumValues: false), isCatalogTruncated: false)
        #expect(definition.encodingNode == .object(["Character": .null, "Damage": .array([.string("DMG"), .string("Harm"), .string("Injury")])]))
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: 10_000))
        #expect(try encoder.encode(definition).text == "Character:\nDamage: [DMG, Harm, Injury]")
    }

    @Test func compactVocabularyPreservesLiteralStringsAndOmitsEmptyAliases() throws {
        let entries = [
            entry("Name", aliases: [], summary: nil, description: nil, children: [], slot: false),
            entry("Hit Points", aliases: ["HP", "current HP", "true", "42", "a: b", "a,b", " a", "a#b", "No", ""], summary: nil, description: nil, children: [], slot: false),
            entry("null", aliases: [], summary: nil, description: nil, children: [], slot: false),
            entry("Age", aliases: [], summary: "Years lived", description: nil, children: [], slot: false)
        ]
        let definition = SBJProjectedDataDefinition(entries: entries, options: .init(aliases: true, summary: true, description: false, structural: false, enumValues: false), isCatalogTruncated: false)
        let expected = #"Age: {summary: Years lived}"# + "\n" + #"Hit Points: ["", " a", "42", HP, "No", "a#b", "a,b", "a: b", current HP, "true"]"# + "\nName:\n" + #""null":"#
        for anchors in [false, true] {
            let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: anchors), context: .init(nomenclature: .essential, maximumUTF8Bytes: 10_000))
            #expect(try encoder.encode(definition).text == expected)
        }
        let yaml = SBJYAMLStructuralEncoding(anchors: false)
        #expect(yaml.render(.object(["Name": .null, "Value": .string("HP")]), compactDataDefinition: false) == #""Name": null"# + "\n" + #""Value": "HP""#)
    }

    @Test func conflictingDefinitionsPreserveAmbiguityAndCommonAliases() throws {
        let entries = [
            entry("Damage", aliases: ["DMG"], summary: "Inflicted", description: nil, children: [], slot: false),
            entry("Damage", aliases: ["Harm"], summary: "Inflicted", description: "Attack damage", children: [], slot: false),
            entry("Damage", aliases: ["Injury"], summary: "Sustained", description: nil, children: [], slot: false),
            entry("Damage", aliases: ["Damage points"], summary: nil, description: nil, children: [], slot: false)
        ]
        let definition = SBJProjectedDataDefinition(entries: entries, options: .init(aliases: true, summary: true, description: true, structural: false, enumValues: false), isCatalogTruncated: false)
        let inflicted = SBJEncodingNode.object(["aliases": .array([.string("DMG"), .string("Harm")]), "summary": .string("Inflicted"), "description": .string("Attack damage")])
        let sustained = SBJEncodingNode.object(["aliases": .array([.string("Injury")]), "summary": .string("Sustained")])
        #expect(definition.encodingNode == .object(["Damage": .object(["aliases": .array([.string("Damage points")]), "definitions": .array([inflicted, sustained])])]))
    }

    @Test func structuralEncodingPreservesRepeatedNamesAndHierarchy() throws {
        let a = entry("Damage", aliases: ["DMG"], summary: nil, description: nil, children: [], slot: false)
        let b = entry("Damage", aliases: ["Injury"], summary: nil, description: nil, children: [], slot: false)
        let root = entry("Character", aliases: [], summary: nil, description: nil, children: [a, b], slot: false)
        let definition = SBJProjectedDataDefinition(entries: [root], options: .init(aliases: true, summary: false, description: false, structural: true, enumValues: false), isCatalogTruncated: false)
        #expect(definition.encodingNode == .object(["Character": .object(["children": .array([.object(["Damage": .array([.string("DMG")])]), .object(["Damage": .array([.string("Injury")])])])])]))
        let empty = entry("Name", aliases: [], summary: nil, description: nil, children: [], slot: false)
        let hierarchy = entry("Character", aliases: [], summary: nil, description: nil, children: [empty, a, b], slot: false)
        let compact = SBJProjectedDataDefinition(entries: [hierarchy], options: .init(aliases: true, summary: false, description: false, structural: true, enumValues: false), isCatalogTruncated: false)
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: 10_000))
        #expect(try encoder.encode(compact).text == "Character: {children: [{Name: }, {Damage: [DMG]}, {Damage: [Injury]}]}")
    }
}

#if DEBUG
import SBJStructure

extension SBJDataDefinitionTests {
    @Test func enumCaseVocabularyIsOptInWithoutLosingPayloadFields() throws {
        let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        let projection = SBJStaticSchemaProjection(source: source)
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: 1_000_000))
        for structural in [false, true] {
            let omitted = try encoder.encode(projection.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: structural))).text
            let explicitlyOmitted = try encoder.encode(projection.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: structural, enumValues: false))).text
            let included = try encoder.encode(projection.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: structural, enumValues: true))).text
            #expect(omitted == explicitlyOmitted)
            #expect(!omitted.contains("Breakfast:"))
            #expect(included.contains("Breakfast:"))
            #expect(!omitted.contains("Oven settings:"))
            #expect(included.contains("Oven settings:"))
            #expect(omitted.contains("Explanation:"))
            #expect(included.contains("Explanation:"))
            #expect(!included.contains("Roast until browned"))
        }
    }

    @Test func projectionUsesDeclaredNamesAndIndependentOptionsWithoutRuntimeData() throws {
        let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        let projection = SBJStaticSchemaProjection(source: source)
        let definition = projection.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: false, enumValues: false))
        guard case .object(let dictionary) = definition.encodingNode else { Issue.record("Expected static dictionary"); return }
        #expect(definition.termCount == dictionary.count)
        #expect(dictionary["Finishing ingredient"] == .array([.string("Garnish"), .string("Topping")]))
        #expect(dictionary["garnish"] == nil)
        #expect(dictionary["stock-001"] == nil)
        #expect(dictionary["reserve"] == nil)
        #expect(dictionary["Element"] == nil)
        let encoder = try SBJStructuralEncoder(encoding: .yaml(anchors: false), context: .init(nomenclature: .essential, maximumUTF8Bytes: 1_000_000))
        let basic = try encoder.encode(definition)
        #expect(!basic.text.contains("stock-001"))
        #expect(!basic.text.contains("Olive oil"))
        #expect(!basic.text.contains("The number of portions the recipe is intended to make."))
        let summaries = try encoder.encode(projection.dataDefinition(options: .init(aliases: false, summary: true, description: false, structural: false, enumValues: false)))
        #expect(summaries.text.contains("The number of portions the recipe is intended to make."))
        #expect(!summaries.text.contains("The recipe makes between 1 and 24 portions."))
        #expect(!summaries.text.contains("Topping"))
        let details = try encoder.encode(projection.dataDefinition(options: .init(aliases: false, summary: false, description: true, structural: false, enumValues: false)))
        #expect(details.text.contains("The recipe makes between 1 and 24 portions."))
        #expect(!details.text.contains("The number of portions the recipe is intended to make."))
    }
}
#endif
