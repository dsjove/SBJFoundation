import XCTest
@testable import SBJStructure

@SBJStructure
private struct SemanticCatalogJacket: Codable {
    var size: String = ""
}

@SBJStructure
private struct SemanticCatalogPerson: Codable {
    var jacket: SemanticCatalogJacket = .init()
}

@SBJStructure
private struct SemanticCatalogDocument: Codable {
    var people: [String: SemanticCatalogPerson] = [:]
    var optionalJacket: SemanticCatalogJacket? = nil
}

final class SBJStructuralSemanticCatalogTests: XCTestCase {
    func testEmptyCollectionsStillExposeDeclaredPaths() throws {
        let catalog = SBJStructuralSemanticCatalog(type: SemanticCatalogDocument.self)
        let path: [SBJStructuralSemanticStep] = [.property("people"), .member, .dictionaryValue, .property("jacket"), .property("size")]
        let declaration = try XCTUnwrap(catalog.declarations.first { $0.path == path })
        XCTAssertTrue(declaration.vocabulary.contains("jacket"))
        XCTAssertTrue(declaration.vocabulary.contains("size"))
        XCTAssertTrue(catalog.declarations.contains { $0.path == [.property("optionalJacket"), .optionalMember, .property("size")] })
        let ranked = catalog.ranked(limit: 1) { $0.path == path ? 1 : 0 }
        XCTAssertEqual(ranked.first?.declaration.path, path)
        XCTAssertTrue(catalog.ranked(limit: 10) { _ in .nan }.isEmpty)
    }

    func testDepthLimitIsExplicit() {
        let catalog = SBJStructuralSemanticCatalog(type: SemanticCatalogDocument.self, maximumDepth: 0)
        XCTAssertEqual(catalog.declarations.count, 1)
        XCTAssertTrue(catalog.declarations[0].truncated)
    }
}

@SBJStructureExtension
extension SemanticCatalogPerson {
    static let jacketNomenclature = SBJNomenclature(title: "Jacket", aliases: ["Coat", "Outerwear"])
}

@SBJStructure
private struct SemanticCatalogMetadata: Codable {
    let fixed: SemanticCatalogJacket
    @SBJInteger(range: 0...10)
    var amount: Int = 3
    @SBJDictionary(key: [SBJStringRules(minLength: 2)], value: [SBJIntegerRules(min: 0)])
    var counts: [String: Int] = [:]
    var distance: UnitValue<LengthUnit>? = nil
}

@SBJStructure
private indirect enum SemanticCatalogChoice: Codable {
    case none
    case jacket(value: SemanticCatalogJacket)
    case nested(value: SemanticCatalogChoice)
}

extension SBJStructuralSemanticCatalogTests {
    func testMetadataAndBranch() throws {
        let catalog = SBJStructuralSemanticCatalog(type: SemanticCatalogMetadata.self)
        let fixed = try XCTUnwrap(catalog.declaration(at: [.property("fixed"), .property("size")]))
        XCTAssertFalse(fixed.isWritable)
        XCTAssertTrue(fixed.declaredType == String.self)
        let amount = try XCTUnwrap(catalog.declaration(at: [.property("amount")]))
        XCTAssertEqual(SBJConstraintProjection(amount.constraints).integerRange, 0...10)
        let key = try XCTUnwrap(catalog.declaration(at: [.property("counts"), .member, .dictionaryKey]))
        XCTAssertFalse(key.isWritable)
        XCTAssertFalse(key.constraints.isEmpty)
        let value = try XCTUnwrap(catalog.declaration(at: [.property("counts"), .member, .dictionaryValue]))
        XCTAssertTrue(value.isWritable)
        XCTAssertFalse(value.constraints.isEmpty)
        let distance = try XCTUnwrap(catalog.declaration(at: [.property("distance")]))
        XCTAssertEqual(distance.kind, .optional)
        XCTAssertEqual(distance.optionalDepth, 1)
        let atomic = try XCTUnwrap(catalog.declaration(at: distance.path + [.optionalMember]))
        XCTAssertTrue(atomic.isAtomic)
        XCTAssertTrue(catalog.descendants(of: atomic.path).isEmpty)
        let branch = SBJStructuralSemanticCatalog(type: SemanticCatalogDocument.self, branch: [.property("people"), .member, .dictionaryValue, .property("jacket")])
        XCTAssertEqual(branch.declarations.count, 2)
        XCTAssertTrue(branch.declarations.last?.vocabulary.contains("Coat") == true)
        XCTAssertFalse(branch.declarations.last?.localVocabulary.contains("Coat") == true)
    }

    func testResolutionUsesExistingMutationLocations() throws {
        var document = SemanticCatalogDocument()
        document.people = ["John": .init(jacket: .init(size: "Large")), "Mary": .init(jacket: .init(size: "Small"))]
        let catalog = SBJStructuralSemanticCatalog(type: SemanticCatalogDocument.self)
        let path: [SBJStructuralSemanticStep] = [.property("people"), .member, .dictionaryValue, .property("jacket"), .property("size")]
        let all = catalog.resolve(in: document, path: path, limit: 1)
        XCTAssertTrue(all.truncated)
        let resolved = catalog.resolve(in: document, path: path) { $0.dictionaryKey as? String == "John" }
        XCTAssertEqual(resolved.occurrences.count, 1)
        let john = try XCTUnwrap(resolved.occurrences.first)
        XCTAssertEqual(john.value as? String, "Large")
        XCTAssertTrue(john.isWritable)
        let location = try XCTUnwrap(john.locationPath)
        let changed = try SBJStructuralMutation.replacing(document, at: location[...], with: "Medium")
        XCTAssertEqual(changed.people["John"]?.jacket.size, "Medium")
        XCTAssertEqual(changed.people["Mary"]?.jacket.size, "Small")
        let key = catalog.resolve(in: document, path: [.property("people"), .member, .dictionaryKey]) { $0.dictionaryKey as? String == "John" }
        XCTAssertEqual(key.occurrences.first?.value as? String, "John")
        XCTAssertNil(key.occurrences.first?.locationPath)
        XCTAssertEqual(catalog.resolve(in: document, path: [.property("optionalJacket")]).occurrences.count, 1)
        XCTAssertTrue(catalog.resolve(in: document, path: [.property("optionalJacket"), .property("size")]).occurrences.isEmpty)
    }

    func testEnumCasesAndRecursiveTermination() throws {
    let catalog = SBJStructuralSemanticCatalog(
        type: SemanticCatalogChoice.self
    )

    let root = try XCTUnwrap(catalog.declaration(at: []))
    XCTAssertEqual(
        root.cases.map(\.sourceName),
        ["none", "jacket", "nested"]
    )

    let nested: [SBJStructuralSemanticStep] = [
        .enumPayload(caseName: "nested", name: "Value")
    ]

    let recursive = try XCTUnwrap(
        catalog.declaration(at: nested)
    )

    XCTAssertTrue(
        recursive.declaredType == SemanticCatalogChoice.self
    )
    XCTAssertTrue(recursive.truncated)

    let path: [SBJStructuralSemanticStep] = [
        .enumPayload(caseName: "jacket", name: "Value"),
        .property("size")
    ]

    XCTAssertNotNil(catalog.declaration(at: path))

    XCTAssertTrue(
        catalog.resolve(
            in: SemanticCatalogChoice.none,
            path: path
        ).occurrences.isEmpty
    )

    XCTAssertEqual(
        catalog.resolve(
            in: SemanticCatalogChoice.jacket(
                value: .init(size: "L")
            ),
            path: path
        ).occurrences.first?.value as? String,
        "L"
    )
}
}


@SBJStructure
private struct SemanticIdentity: Codable, Hashable {
    var id: String = ""
}

@SBJStructure
private struct SemanticNamedItem: Codable, Hashable {
    var identity: SemanticIdentity = .init()
    var name: String = "John"
}

@SBJStructure
private struct SemanticCollectionFixture: Codable {
    @SBJArray(elementName: \SemanticNamedItem.name, uniqueBy: \SemanticNamedItem.identity.id)
    var people: [SemanticNamedItem] = []
    @SBJDictionary(elementName: \SemanticNamedItem.name)
    var named: [String: SemanticNamedItem] = [:]
    var keyed: [String: SemanticNamedItem] = [:]
    @SBJSet(elementName: \SemanticNamedItem.name)
    var set: Set<SemanticNamedItem> = []
    @SBJOptional(required: false, elementName: \SemanticNamedItem.name)
    var spouse: SemanticNamedItem? = nil
    var groups: [[SemanticNamedItem]]? = nil
    var nestedOptional: Int?? = .some(nil)
}

extension SBJStructuralSemanticCatalogTests {
    func testSemanticNamesAndTypedIdentity() throws {
        var model = SemanticCollectionFixture()
        let john = SemanticNamedItem(identity: .init(id: "a"), name: "John")
        let other = SemanticNamedItem(identity: .init(id: "b"), name: "John")
        model.people = [john, other]
        model.named = ["programmatic-a": john, "programmatic-b": other]
        model.keyed = ["admin": john]
        model.set = [john, other]
        model.spouse = john
        let catalog = SBJStructuralSemanticCatalog(type: SemanticCollectionFixture.self)
        let people: [SBJStructuralSemanticStep] = [.property("people"), .member]
        let matches = catalog.resolve(in: model, path: people) { $0.semanticKey == "John" }.occurrences
        XCTAssertEqual(matches.count, 2)
        XCTAssertEqual(Set(matches.map(\.identityPath)).count, 2)
        XCTAssertTrue(matches.allSatisfy { !$0.isPositional })
        model.people.reverse()
        let moved = catalog.resolve(in: model, path: people).occurrences
        XCTAssertEqual(moved.last?.identityPath, matches.first?.identityPath)
        XCTAssertNotEqual(moved.last?.locationPath, matches.first?.locationPath)
        XCTAssertEqual(catalog.resolve(in: model, path: [.property("named"), .member, .dictionaryValue]) { $0.semanticKey == "John" }.occurrences.count, 2)
        XCTAssertEqual(catalog.resolve(in: model, path: [.property("keyed"), .member, .dictionaryValue]).occurrences.first?.members.last?.semanticKey, "admin")
        XCTAssertEqual(catalog.resolve(in: model, path: [.property("set"), .member]) { $0.semanticKey == "John" }.occurrences.count, 2)
        let spouse: [SBJStructuralSemanticStep] = [.property("spouse")]
        XCTAssertEqual(catalog.resolve(in: model, path: spouse).occurrences.first?.collectionCount, 1)
        XCTAssertEqual(catalog.resolve(in: model, path: spouse + [.optionalMember, .property("name")]) { $0.semanticKey == "John" }.occurrences.first?.value as? String, "John")
        XCTAssertEqual(catalog.resolve(in: model, path: spouse + [.property("name")]).occurrences.first?.value as? String, "John")
        XCTAssertTrue(catalog.resolve(in: model, path: spouse + [.optionalMember]) { $0.semanticKey == "Mary" }.occurrences.isEmpty)
        let spouseValue = try XCTUnwrap(catalog.resolve(in: model, path: spouse + [.optionalMember]).occurrences.first)
        let location = try XCTUnwrap(spouseValue.locationPath)
        XCTAssertTrue(spouseValue.isWritable)
        let replaced = try SBJStructuralMutation.replacing(model, at: location[...], with: other)
        XCTAssertEqual(replaced.spouse?.identity.id, "b")
        model.spouse = nil
        XCTAssertEqual(catalog.resolve(in: model, path: spouse).occurrences.first?.collectionCount, 0)
        XCTAssertTrue(catalog.resolve(in: model, path: spouse + [.optionalMember]).occurrences.isEmpty)
    }

    func testNestedCollectionCounts() {
        var model = SemanticCollectionFixture()
        let catalog = SBJStructuralSemanticCatalog(type: SemanticCollectionFixture.self)
        let groups: [SBJStructuralSemanticStep] = [.property("groups")]
        XCTAssertEqual(catalog.resolve(in: model, path: groups).occurrences.first?.collectionCount, 0)
        model.groups = []
        XCTAssertEqual(catalog.resolve(in: model, path: groups).occurrences.first?.collectionCount, 1)
        XCTAssertEqual(catalog.resolve(in: model, path: groups + [.optionalMember]).occurrences.first?.collectionCount, 0)
        model.groups = [[.init()], []]
        XCTAssertEqual(catalog.resolve(in: model, path: groups + [.optionalMember, .member]).occurrences.compactMap(\.collectionCount), [1, 0])
        XCTAssertEqual(catalog.resolve(in: model, path: groups + [.member, .member, .property("name")]).occurrences.first?.value as? String, "John")
        let nested: [SBJStructuralSemanticStep] = [.property("nestedOptional")]
        XCTAssertEqual(catalog.resolve(in: model, path: nested).occurrences.first?.collectionCount, 1)
        XCTAssertEqual(catalog.resolve(in: model, path: nested + [.optionalMember]).occurrences.first?.collectionCount, 0)
    }
}
