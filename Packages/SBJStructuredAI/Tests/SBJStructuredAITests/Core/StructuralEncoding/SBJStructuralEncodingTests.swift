import Testing
import SBJStructure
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
            .init(title: "Third", aliases: ["alternate"], tags: "a", children: body)
        ])
        let plain = SBJYAMLStructuralEncoding(useAnchors: false).encodeSchema(root)
        let anchored = SBJYAMLStructuralEncoding().encodeSchema(root)
        #expect(SBJYAMLStructuralEncoding().useAnchors)
        #expect(anchored == SBJYAMLStructuralEncoding(useAnchors: true).encodeSchema(root))
        #expect(!plain.contains("&s1"))
        #expect(!plain.contains("*s1"))
        #expect(anchored.hasPrefix("document:\n"))
        #expect(anchored.contains("\nanchors:\n"))
        #expect(anchored.contains("first: *s1"))
        #expect(anchored.contains("second: *s1"))
        #expect(anchored.contains("!a third: *s1 # alternate"))
        #expect(anchored.utf8.count < plain.utf8.count)
        #expect(plain.contains("!o hit points: # hp"))
    }

    @Test func representativeTypeNamesDoNotAffectAnchorIdentity() {
        let body = [Node(title: "Value", children: [], bodyTypeName: "Int")]
        let other = [Node(title: "Value", children: [], bodyTypeName: "Double")]
        let different = [Node(title: "Other", children: [])]
        let root = Node(title: "root", children: [
            .init(title: "First", children: body, bodyTypeName: "FirstRule"),
            .init(title: "Second", tags: "o", children: other, bodyTypeName: "SecondRule"),
            .init(title: "Third", children: different, bodyTypeName: "FirstRule"),
            .init(title: "Fourth", children: different, bodyTypeName: "ThirdRule")
        ])
        let encoded = SBJYAMLStructuralEncoding().encodeSchema(root)
        #expect(encoded.contains("FirstRule: &s1"))
        #expect(encoded.contains("FirstRule_2: &s2"))
        #expect(encoded.contains("first: *s1"))
        #expect(encoded.contains("!o second: *s1"))
        #expect(encoded.contains("third: *s2"))
        #expect(!encoded.contains("SecondRule:"))
    }

    @Test func declaredBodyTypeSurvivesContainerUnwrapping() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJNestedSchemaFixture())
        let root = try #require(snapshot.schemaRoot)
        let equipment = try #require(root.children.first { $0.title.lowercased() == "equipment" })
        #expect(equipment.bodyTypeName == "SBJSemanticReadFixtureItem")
        let yaml = SBJYAMLStructuralEncoding().encodeKeyPaths(snapshot)
        #expect(yaml.contains("SBJSemanticReadFixtureItem: &s"))
    }

    @Test func yamlAnchorIdentityPreservesChildMetadata() {
        let root = Node(title: "root", children: [
            .init(title: "First", children: [.init(title: "Name", aliases: ["label"], children: [])]),
            .init(title: "Second", children: [.init(title: "NAME", aliases: ["LABEL"], children: [])]),
            .init(title: "Third", children: [.init(title: "Name", aliases: ["other"], children: [])]),
            .init(title: "Fourth", children: [.init(title: "Name", aliases: ["label"], tags: "o", children: [])])
        ])
        let encoded = SBJYAMLStructuralEncoding().encodeSchema(root)
        #expect(encoded.contains("first: *s1"))
        #expect(encoded.contains("second: *s1"))
        #expect(encoded.contains("third:\n    name: # other"))
        #expect(encoded.contains("fourth:\n    !o name: # label"))
        #expect(!encoded.contains("&s2"))
    }

    @Test func yamlSchemaOmitsExplicitNullLeaves() {
        let root = Node(title: "root", children: [
            .init(title: "Name", children: []),
            .init(title: "Age", tags: "o", children: []),
            .init(title: "Notes", aliases: ["remarks"], tags: "a", children: []),
            .init(title: "Health", children: [.init(title: "HP", children: [])])
        ])
        let expected = "document:\n  name:\n  !o age:\n  !a notes: # remarks\n  health:\n    hp:"
        for useAnchors in [false, true] {
            #expect(SBJYAMLStructuralEncoding(useAnchors: useAnchors).encodeSchema(root) == expected)
        }
    }

    @Test func expandedAndYAMLUseSameSnapshot() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJNestedSchemaFixture())
        let flat = SBJExpandedKeyPathEncoding()
        let yaml = SBJYAMLStructuralEncoding()
        #expect(flat.encodeKeyPaths(snapshot) == snapshot.structuralDescription())
        #expect(yaml.encodeKeyPaths(snapshot).contains("equipment:"))
        #expect(yaml.encodeKeyPaths(snapshot).contains("!aodds equipment:"))
        #expect(flat.completeInstructions(domain: "Test", snapshot: snapshot) == flat.baseInstructions(domain: "Test") + "\n\n" + flat.structureHeading + "\n" + snapshot.structuralDescription())
        #expect(yaml.completeInstructions(domain: "Test", snapshot: snapshot).hasSuffix(yaml.encodeKeyPaths(snapshot)))
        #expect(!yaml.completeInstructions(domain: "Test", snapshot: snapshot).contains("─── document snapshot ───"))
        let withDocument = SBJYAMLStructuralEncoding(includeDocumentInInstructions: true)
        #expect(withDocument.completeInstructions(domain: "Test", snapshot: snapshot).hasSuffix(withDocument.encodeDocument(snapshot)))
    }

    @Test func sessionPolicyIsIndependentOfStrategy() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJNestedSchemaFixture())
        let encoding = InstructionProbeEncoding()
        let instructions = SBJSessionInstructions(domain: "Domain first", documentName: "document", encoding: encoding, allowsMutation: false)
        let full = instructions.complete(snapshot: snapshot)
        #expect(full.hasPrefix("Domain first\n\n"))
        #expect(full.contains("probe schema guidance"))
        #expect(full.contains("probe path guidance"))
        #expect(full.contains("probe read guidance"))
        #expect(!full.contains("Propose edits"))
        #expect(!full.contains("Respond naturally to general conversation"))
        let editable = SBJSessionInstructions(domain: "Domain first", documentName: "document", encoding: encoding, allowsMutation: true)
        #expect(editable.package.contains("after approval and successful persistence"))
        #expect(editable.complete(snapshot: snapshot) == encoding.completeInstructions(domain: "Domain first", snapshot: snapshot, allowsMutation: true))
        #expect(full.contains("Use readValue for current values"))
        #expect(full.contains("Answer schema key path questions without tools."))
        #expect(full.contains("─── probe schema ───\nprobe schema data"))
        #expect(full.hasSuffix("probe document data"))
        #expect(!full.contains("The key listing is the complete declared schema"))
        #expect(!full.contains("The YAML document mapping is the declared schema"))
        #expect(full == encoding.completeInstructions(domain: "Domain first", snapshot: snapshot))
    }

    @Test func appDocumentName() {
        let text = SBJYAMLStructuralEncoding().baseInstructions(domain: "Role Playing Game", documentName: "Character")
        #expect(text.contains("current Character."))
        #expect(text.contains("Separate field names with periods"))
        #expect(text.contains("YAML aliases begin with * followed by an anchor identifier."))
        #expect(text.contains("Treat the fields of the matching anchor as child fields"))
        #expect(!text.contains("details.name"))
        #expect(!text.contains("For example"))
        #expect(text.contains("use readKeys on the collection"))
        #expect(text.contains("memberRequired means"))
    }

    @Test func readResultUsesSelectedEncoding() {
        let result = SBJSemanticReadResult.value(.init(value: .object(["hp": .signed(42)]), title: "Health", state: nil, count: nil, memberCount: nil))
        #expect(SBJExpandedKeyPathEncoding().encodeReadResult(result) == result.promptText)
        #expect(SBJYAMLStructuralEncoding().encodeReadResult(result) == "value:\n  \"hp\": 42")
        #expect(SBJYAMLStructuralEncoding().encodeReadResult(.status(.unset)) == "status: unset")
    }
}

private struct InstructionProbeEncoding: SBJStructuralEncoding {
    let name = "Instruction probe"
    let schemaInstructions = "probe schema guidance"
    let keyPathInstructions = "probe path guidance"
    let readInstructions = "probe read guidance"
    let documentInstructions = "probe document guidance"
    let structureHeading = "─── probe schema ───"
    let includeDocumentInInstructions = true
    func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String { "probe schema data" }
    func encodeDocument(_ snapshot: SBJSemanticReadSnapshot) -> String { "probe document data" }
    func encodeValue(_ value: SBJSemanticValue) -> String { "probe value" }
}
