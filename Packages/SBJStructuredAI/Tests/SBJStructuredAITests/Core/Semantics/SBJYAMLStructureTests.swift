import Testing
@testable import SBJStructuredAI

@Suite("YAML information hierarchy")
struct SBJYAMLStructureTests {
    typealias Node = SBJYAMLStructure.Node
    @Test func repeatedShapesPreserveNamesAndAliases() {
        let a = Node(title: "First", aliases: ["one"], kind: .structure, optional: false, children: [.init(title: "Hit Points", aliases: ["HP"], kind: .leaf, optional: true, children: [])])
        let b = Node(title: "Second", aliases: ["two"], kind: .structure, optional: false, children: a.children)
        let root = Node(title: "Ignored", kind: .structure, optional: false, children: [a, b])
        let yaml = SBJYAMLStructure.render(root, rootWord: "character", usesTemplates: true)
        #expect(yaml.hasPrefix("character: {"))
        #expect(yaml.contains("First: &1 { # one"))
        #expect(yaml.contains("Hit Points: !o  # HP"))
        #expect(yaml.contains("Second: *1 # two"))
        let expanded = SBJYAMLStructure.render(root, rootWord: "character", usesTemplates: false)
        #expect(!expanded.contains("&1"))
        #expect(!expanded.contains("*1"))
        #expect(expanded.contains("Second: { # two"))
    }
    @Test func namedPathsAndRoot() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture(), rootWord: "character")
        #expect(snapshot.structuralDescription().hasPrefix("character: {"))
        #expect(try snapshot.relativeToolPath(["character", "Record level"]) == ["Record level"])
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["Record level"]).readValue == .signed(9))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["Experience level"]).readValue == .signed(9))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["Items", "@2", "Training tier"]).readValue == .signed(8))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["Items", "*", "Rank number"]).memberRequest?.action == .replace)
        #expect(try snapshot.modelQuery(.describe, stringKeyPath: ["Items", "*", "Rank number"]).metadata?["title"] == .text("Rank number"))
        #expect(throws: (any Error).self) { try snapshot.relativeToolPath(["root", "Items"]) }
    }
}
