import Foundation
import Testing
import SBJLocalization
import SBJStructure
@testable import SBJStructuredSemantics

// Targeted language and access-control cases not naturally present in the recipe.
@SBJStructure
private struct MethodDispatchFixture {
    var value = 2
    static let formatNomenclature = SBJNomenclature(title: "Format value", children: ["number": .init(title: "Number to format")])
    static let valueAfterAddingNomenclature = SBJNomenclature(title: "Projected value")
    static let addNomenclature = SBJNomenclature(title: "Add value")
    static let excludedNomenclature = SBJNomenclature(title: "Excluded")
    static let asyncMethodNomenclature = SBJNomenclature(title: "Async")
    static let orphan_inputNomenclature = SBJNomenclature(title: "Not a method definition")
    func orphan(_ input: Int) -> Int { input }
    func unlabelledHelper() -> Int { value }

    func format(_ number: Int) -> String { "integer \(number)" }
    func format(_ text: String) -> String { "text \(text)" }
    func valueAfterAdding(_ amount: Int) -> Int { value + amount }
    mutating func add(_ amount: Int) { value += amount }

    @SBJExclude func excluded() -> Int { value }
    private func privateHelper() -> Int { value }
    static func staticHelper() -> Int { 1 }
    func generic<T>(_ input: T) -> T { input }
    func asyncMethod() async -> Int { value }
    func variadic(_ values: Int...) -> Int { values.count }
    func inoutMethod(_ input: inout Int) { input += 1 }
    func closureMethod(_ body: () -> Int) -> Int { body() }
}

@SBJStructure
private struct ImmutableMethodOwner {
    let fixed = MethodDispatchFixture()
}

@SBJStructure
private struct GenericMethodOwner<T> {
    var value: T
    static var replacingNomenclature: SBJNomenclature { .init(title: "Replacement") }
    func replacing(with replacement: T) -> Self { .init(value: replacement) }
}

@SBJStructure
private struct ExtensionComputedMethodOwner {
    var value: Int = 2
    func incremented() -> Int { value + 1 }
}

@SBJStructureExtension
extension ExtensionComputedMethodOwner {
    static let incrementedNomenclature = SBJNomenclature(title: "Incremented value")
}

struct SBJStructuralMethodTests {
    @Test func overloadIdentityAndExclusions() throws {
        let all = MethodDispatchFixture.sbjMethods
        #expect(Set(all.map { $0.definition.sourceName }) == ["format", "valueAfterAdding", "add"])
        let formats = all.filter { $0.definition.sourceName == "format" }
        #expect(formats.count == 2)
        #expect(Set(formats.map { $0.definition.identifier }).count == 2)
        let integer = try #require(formats.first { $0.definition.parameters.first?.valueType == Int.self })
        let text = try #require(formats.first { $0.definition.parameters.first?.valueType == String.self })
        #expect(integer.definition.displayName == "Format value")
        #expect(text.definition.displayName == "Format value")
        #expect(integer.definition.parameters.first?.displayName == "Number to format")
        #expect(text.definition.parameters.first?.displayName == "Text")
        #expect(MethodDispatchFixture._sbjDeclaredMethods.allSatisfy { $0.definition.sourceName != "orphan" })
        #expect(try integer.invoking(on: .init(), arguments: [5]).value as? String == "integer 5")
        #expect(try text.invoking(on: .init(), arguments: ["five"]).value as? String == "text five")
    }

    @Test func nestedReadOnlyReceiverCannotBeMutated() throws {
        let root = ImmutableMethodOwner()
        let catalog = SBJStructuralSemanticCatalog(type: ImmutableMethodOwner.self)
        let declaration = try #require(catalog.declaration(at: [.property("fixed"), .property("value")]))
        #expect(!declaration.isWritable && declaration.declaredType == Int.self)
        let methods = catalog.methods(at: [.property("fixed")])
        let add = try #require(methods.first { $0.definition.sourceName == "add" })
        #expect(!add.isReceiverWritable)
        #expect(throws: SBJMethodInvocationError.immutableReceiver) {
            try catalog.invoking(method: add, in: root, arguments: [3])
        }
        let read = try #require(methods.first { $0.definition.sourceName == "valueAfterAdding" })
        let result = try catalog.invoking(method: read, in: root, arguments: [3])
        #expect(result.value as? Int == 5)
        #expect(result.receiver.fixed.value == 2)
    }

    @Test func genericReceiverTypesRemainConcrete() throws {
        let owner = GenericMethodOwner(value: "original")
        let method = try #require(GenericMethodOwner<String>.sbjMethods.first)
        let parameter = try #require(method.definition.parameters.first)
        #expect(ObjectIdentifier(parameter.valueType) == ObjectIdentifier(String.self))
        #expect(ObjectIdentifier(method.definition.returnType) == ObjectIdentifier(GenericMethodOwner<String>.self))
        let result = try method.invoking(on: owner, arguments: ["replacement"])
        #expect((result.value as? GenericMethodOwner<String>)?.value == "replacement")
        #expect(result.receiver.value == "original")
    }

    @Test func propertyAndMethodNomenclatureDoNotRequireMethodKeyPaths() throws {
        let method = try #require(ExtensionComputedMethodOwner.sbjMethods.first { $0.definition.sourceName == "incremented" })
        #expect(method.definition.displayName == "Incremented value")
        #expect(ExtensionComputedMethodOwner.propertyMetadata(for: \.value)?.sourceName == "value")
    }
}
