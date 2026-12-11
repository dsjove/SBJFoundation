import SBJStructure
import Testing
@testable import SBJStructuredAI

@SBJStructure
struct SBJNestedSchemaFixture {
    var equipment: [[String: [String: Set<SBJSemanticReadFixtureItem>]]?] = [
        ["outer": ["inner": [.init(name: "Quartz", rank: 11)]]]
    ]
    var absent: [[SBJSemanticReadFixtureItem]?]? = nil
    var nestedOptionals: Int?? = nil
    var direct = SBJSemanticReadFixtureItem()
    var optional: SBJSemanticReadFixtureItem? = nil
    var notes: [String?] = []
}

@Suite("Expanded key-path schema")
struct SBJKeyPathSchemaTests {
    typealias Node = SBJKeyPathSchema.Node

    @Test func fullKeyDumpExpandsRepeatedBodiesAndNestedTags() {
        let leaf = Node(title: "Hit Points", aliases: ["HP"], tags: "o", children: [])
        let root = Node(title: "Ignored", children: [
            .init(title: "First", children: [leaf]),
            .init(title: "Second", aliases: ["Two"], tags: "aodds", children: [leaf])
        ])
        #expect(SBJKeyPathSchema.entries(root).map(\.text).joined(separator: "\n") == """
        first
        first, hit points !o # hp
        second !aodds # two
        second, *, *, *, hit points !o # hp
        """)
    }

    @Test func quotesLiteralWildcardAndCommentDelimiter() {
        let root = Node(title: "root", children: [
            .init(title: "Items", tags: "a", children: [
                .init(title: "*", aliases: ["hash#alias"], children: [])
            ])
        ])
        #expect(SBJKeyPathSchema.entries(root).map(\.text) == [
            "items !a", #"items, *, "*" # "hash#alias""#
        ])
    }

    @Test func instructionAssembly() {
        let domain = "Business domain: test"
        #expect(SBJSessionInstructions(domain: domain, documentName: "document", encoding: SBJExpandedKeyPathEncoding(), allowsMutation: false).base ==
                domain + "\n\n" + SBJExpandedKeyPathEncoding().instructions.joined(separator: "\n"))
    }

    @Test func nestedTagsFromDeclaredSwiftTypes() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJNestedSchemaFixture())
        let expanded = SBJExpandedKeyPathEncoding().encodeKeyPaths(snapshot)
        #expect(expanded.contains("equipment !aodds"))
        #expect(expanded.contains("absent !oaoa"))
        let nestedOptionals = try #require(snapshot.declaredName(for: [.field("nestedOptionals")])).lowercased()
        #expect(expanded.contains("\(nestedOptionals) !oo"))
        #expect(expanded.contains("notes !ao"))
        #expect(expanded.contains("equipment, *, *, *, rank number"))
        #expect(expanded.contains("optional, rank number"))
    }

    @Test func structuralPathsAndNestedMemberResolution() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJNestedSchemaFixture())
        let metadata = try snapshot.modelQuery(.describe, stringKeyPath: ["equipment", "*", "*", "*", "rank number"])
        #expect(metadata.metadata?["type"] == .text("Int"))
        let absent = try snapshot.modelQuery(.describe, stringKeyPath: ["absent", "*", "*", "rank number"])
        #expect(absent.metadata?["title"] == .text("Rank number"))
        #expect(try snapshot.modelQuery(.describe, stringKeyPath: ["equipment", "*", "*", "*", "*", "rank number"]).metadata == nil)
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["equipment", "*"]).memberRequest?.action == .replace)
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["equipment", "@1", "outer", "*"]).memberRequest?.action == .replace)
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["equipment", "@1", "outer", "inner", "rank number"]).memberRequest?.action == .insert)
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["equipment", "@1", "outer", "inner", "where content has:Quartz", "rank number"]).readValue == .signed(11))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["absent", "*", "*", "rank number"]).state == .unset)
        #expect(try snapshot.modelQuery(.describe, stringKeyPath: ["equipment"]).metadata?["title"] != nil)
    }

    @Test func namedPathsAndRoot() throws {
        let snapshot = try SBJSemanticReadSnapshot(instance: SBJSemanticReadFixture())
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["record level"]).readValue == .signed(9))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["experience level"]).readValue == .signed(9))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["items", "@2", "training tier"]).readValue == .signed(8))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["items", "*", "rank number"]).memberRequest?.action == .replace)
        #expect(try snapshot.modelQuery(.describe, stringKeyPath: ["items", "*", "rank number"]).metadata?["title"] == .text("Rank number"))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["lookup", "a/b~c"]).readValue == .signed(23))
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["typedkeys", "second", "rank number"]).readValue == .signed(11))
        #expect(try snapshot.modelQuery(.describe, stringKeyPath: ["lookup", "*"]).metadata?["description"]?.label?.contains("Range 0–100") == true)
        #expect(try snapshot.modelQuery(.read, stringKeyPath: ["root", "items"]).failure != nil)
    }
}
