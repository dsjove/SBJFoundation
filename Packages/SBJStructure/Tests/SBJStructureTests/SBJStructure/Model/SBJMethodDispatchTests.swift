import Foundation
import Testing
import SBJLocalization
@testable import SBJStructure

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

struct SBJMethodDispatchTests {
#if DEBUG
	@Test func overloadIdentityAndExclusions() throws {
		let all = SBJStructureSampleMethodDispatch.sbjMethods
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
		#expect(SBJStructureSampleMethodDispatch._sbjDeclaredMethods.allSatisfy { $0.definition.sourceName != "orphan" })
		#expect(try integer.invoking(on: .init(), arguments: [5]).value as? String == "integer 5")
		#expect(try text.invoking(on: .init(), arguments: ["five"]).value as? String == "text five")
	}
#endif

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
