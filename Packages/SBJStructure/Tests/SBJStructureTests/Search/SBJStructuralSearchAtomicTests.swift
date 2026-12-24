import Testing
@testable import SBJStructure

@Suite("Atomic structural search")
struct SBJStructuralSearchAtomicTests {
	private struct PrivateDetail: SBJStructuralSearchAtomic, CustomStringConvertible {
		let hidden: String
		var description: String { "public summary" }
	}

	@Test("atomic values match their description but not reflected members")
	func stopsReflection() {
		let value = PrivateDetail(hidden: "secret token")
		#expect(!SBJStructuralType.isAtomic(PrivateDetail.self))
		#expect(sbjPredicated(value, search: "public summary"))
		#expect(!sbjPredicated(value, search: "secret token"))
	}

}
