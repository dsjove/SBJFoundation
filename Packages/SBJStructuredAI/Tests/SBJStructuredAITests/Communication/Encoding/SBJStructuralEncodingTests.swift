#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Shared structural sample encoding")
struct SBJStructuralEncodingTests {
    private let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
    private enum Failure: Error { case unexpectedResponse }

    private func encoder(nomenclature: SBJAINomenclatureDisclosure) throws -> SBJStructuralEncoder {
        try .init(encoding: SBJAIConfiguration().encoding,
                  context: .init(nomenclature: nomenclature, maximumUTF8Bytes: 1_000_000))
    }

    @Test func staticProjectionContainsOnlySelectedMetadataAndScopedIDs() async throws {
        let projection = SBJStaticSchemaProjection(source: source)
        let essential = try projection.project(schema: .catalog, nomenclature: .essential)
        let complete = try projection.project(schema: .complete, nomenclature: .complete)
        let a = try encoder(nomenclature: .essential).encode(essential)
        let b = try encoder(nomenclature: .complete).encode(complete)
        #expect(a.utf8Bytes < b.utf8Bytes)
        #expect(a.text.contains("ingredients"))
        #expect(a.text.contains(#""id": 0"#))
        #expect(a.text.components(separatedBy: source.namespace).count == 2)
        #expect(!a.text.contains(#""summary":"#))
        #expect(b.text.contains(#""summary":"#))
        #expect(!a.text.contains(#""constraints":"#))
        #expect(b.text.contains(#""constraints":"#))
        #expect(!a.text.contains("stock-001"))
        #expect(try encoder(nomenclature: .essential).encode(essential).text == a.text)
    }

    @Test func discoveryResponsePhysicallyExcludesUnrequestedMetadata() async throws {
        let projection = SBJStaticSchemaProjection(source: source)
        let encoder = try encoder(nomenclature: .complete)
        let address = SBJDeclarationAddress.path([.property("servings")])
        let bare = source.respond(to: .discovery(.inspect(.init(address: address, facets: [.structure]))))
        let full = source.respond(to: .discovery(.inspect(.init(address: address, facets: [.structure, .nomenclature, .constraints]))))
        let a = try encoder.encode(bare, projection: projection)
        let b = try encoder.encode(full, projection: projection)
        #expect(a.text.contains("servings"))
        #expect(a.text.contains(source.namespace))
        #expect(!a.text.contains(#""nomenclature":"#))
        #expect(!a.text.contains(#""constraints":"#))
        #expect(b.text.contains(#""nomenclature":"#))
        #expect(b.text.contains(#""constraints":"#))
    }

    @MainActor
    @Test func actualRuntimeResponsesPreserveIdentityRevisionAndFailureKind() async throws {
        var sample = SBJStructureSampleModel()
        sample.servings = 6
        let content = sample
        let host = SBJAIHost(read: { .init(id: "recipe", revision: 23, content: content, isolation: .valueSemantic, allowsEditing: false) })
        let runtime = SBJRuntimeSchemaActor(source: source, host: host)
        let projection = SBJStaticSchemaProjection(source: source)
        let encoder = try encoder(nomenclature: .essential)
        let page = SBJSchemaPageRequest(offset: 0, limit: 1)
        let response = await runtime.respond(to: .read(.init(selection: .declaration(.path([.property("servings")]), members: []), projection: .value, page: page)))
        let encoded = try encoder.encode(response, projection: projection)
        #expect(encoded.text.contains(#""kind": "signed", "value": 6"#))
        #expect(encoded.text.contains(#""documentID": "recipe""#))
        #expect(encoded.text.contains(#""revision": 23"#))
        #expect(encoded.text.contains(#""continuation": "complete""#))
        let requirement = await runtime.respond(to: .read(.init(selection: .declaration(.path([.property("ingredients"), .member, .property("name")]), members: []), projection: .value, page: page)))
        let failure = try encoder.encode(requirement, projection: projection)
        #expect(failure.text.contains("memberRequired"))
        #expect(failure.text.contains(#""stepIndex": 1"#))
        #expect(failure.text.contains(#""identity":"#))
    }
}
#endif
