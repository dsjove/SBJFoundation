import Foundation
import Testing
import SBJStructure
@testable import SBJStructuredSemantics

#if DEBUG
struct SBJStructuralMethodTests {
	@Test func nestedReadOnlyReceiverCannotBeMutated() throws {
		let root = SBJStructureSampleImmutableReceiver()
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleImmutableReceiver.self)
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
}
#endif
