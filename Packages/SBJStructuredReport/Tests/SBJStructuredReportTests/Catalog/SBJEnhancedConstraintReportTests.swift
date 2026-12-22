import Foundation
import Testing
import SBJStructure
@testable import SBJStructuredReport

#if DEBUG
@Test func reportIncludesEnhancedConstraintDescriptions() throws {
	let root = try #require(SBJDefinitionCatalog(SBJStructureSampleConstraintEdges.self).types.first {
		ObjectIdentifier($0.swiftType) == ObjectIdentifier(SBJStructureSampleConstraintEdges.self)
	})
	guard case .structure(let fields) = root.content else { Issue.record("Expected structure definition"); return }
	func descriptions(_ name: String) -> String {
		fields.first { $0.swiftIdentifier == name }?.constraints.map(\.description).joined(separator: " | ") ?? ""
	}
	let level = try #require(fields.first { $0.swiftIdentifier == "score" })
	#expect(level.constraints == [.integerRules(.init(min: 1, max: 20))])
	#expect(descriptions("score").contains("1"))
	#expect(descriptions("score").contains("20"))
	#expect(descriptions("number").contains("Maximum"))
	#expect(descriptions("size").contains("Allowed values: Small, Large"))
	#expect(descriptions("size").contains("Pattern: [A-Za-z]+"))
	#expect(descriptions("mass").contains("Measurement minimum"))
	#expect(descriptions("singleKeyScores").contains("Dictionary key"))
	#expect(descriptions("singleKeyScores").contains("strength"))
	#expect(descriptions("singleKeyScores").contains("Dictionary value"))
}
#endif
