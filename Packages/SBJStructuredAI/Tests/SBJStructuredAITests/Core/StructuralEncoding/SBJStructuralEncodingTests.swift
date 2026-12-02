import Testing
@testable import SBJStructuredAI

@Suite("Structural encoding strategies")
struct SBJStructuralEncodingTests {
    typealias Node = SBJKeyPathSchema.Node

    @Test func yamlAnchorsOnlyReuseIdenticalSubtrees() {
        let leaf = Node(title: "Hit Points", aliases: ["HP"], tags: "o", children: [])
        let body = [leaf, Node(title: "Maximum Hit Points", aliases: ["max hp"], tags: "o", children: [])]
        let root = Node(title: "root", children: [
            .init(title: "First", children: body),
            .init(title: "Second", children: body),
            .init(title: "Third", tags: "a", children: body)
        ])
        let plain = SBJYAMLStructuralEncoding().encodeSchema(root)
        let anchored = SBJYAMLStructuralEncoding(useAnchors: true).encodeSchema(root)
        #expect(!plain.contains("&s1"))
        #expect(!plain.contains("*s1"))
        #expect(anchored.contains("first: *s1"))
        #expect(anchored.contains("second: *s1"))
        #expect(anchored.contains("third: !a\n"))
        #expect(anchored.utf8.count < plain.utf8.count)
        #expect(plain.contains("hit points: !o null # hp"))
    }

    @Test func defaultAndYAMLUseSameSnapshot() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJNestedSchemaFixture())
        let flat = SBJExpandedKeyPathEncoding()
        let yaml = SBJYAMLStructuralEncoding()
        #expect(flat.encodeKeyPaths(snapshot) == snapshot.structuralDescription())
        #expect(yaml.encodeKeyPaths(snapshot).contains("equipment:"))
        #expect(yaml.encodeKeyPaths(snapshot).contains("!aodds"))
        #expect(flat.completeInstructions(domain: "Test", snapshot: snapshot) == SBJAIInstructions.completeInstructions(domain: "Test", keyDump: snapshot.structuralDescription()))
        #expect(!yaml.completeInstructions(domain: "Test", snapshot: snapshot).contains("─── document snapshot ───"))
        let withDocument = SBJYAMLStructuralEncoding(includeDocumentInInstructions: true)
        #expect(withDocument.completeInstructions(domain: "Test", snapshot: snapshot).hasSuffix(withDocument.encodeDocument(snapshot)))
    }

    @Test func readResultUsesSelectedEncoding() {
        let result = SBJSemanticReadResult.value(.init(value: .object(["hp": .signed(42)]), title: "Health", state: nil, count: nil, memberCount: nil))
        #expect(SBJExpandedKeyPathEncoding().encodeReadResult(result) == result.promptText)
        #expect(SBJYAMLStructuralEncoding().encodeReadResult(result) == "value:\n  \"hp\": 42")
        #expect(SBJYAMLStructuralEncoding().encodeReadResult(.status(.unset)) == "status: unset")
    }
}
