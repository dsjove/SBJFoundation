import SBJStructure
import Testing
@testable import SBJStructuredSemantics

@SBJStructure(atomic: true)
private struct SemanticPair {
	var first = 1
	var second = 2
}

@SBJStructure
private struct SemanticReadFixture {
	var pair = SemanticPair()
	@SBJFieldPresentation(atomic: false)
	var expanded = SemanticPair()
	var numbers = [1, 2, 3]
	var absent: String? = nil
}

struct SBJSemanticAtomicReadTests {
	@Test func contextualResolutionAndScopedRead() throws {
		let model = SemanticReadFixture()
		let catalog = SBJStructuralSemanticCatalog(type: SemanticReadFixture.self)
		#expect(catalog.declaration(at: [.property("pair"), .property("first")]) != nil)
		let expandedPath: SBJDeclarationPath = [.property("expanded"), .property("first")]
		#expect(catalog.resolve(in: model, path: expandedPath).occurrences.first?.value as? Int == 1)
		let root = try #require(catalog.declaration(at: []))
		let occurrence = try #require(catalog.resolve(in: model, path: []).occurrences.first)
		var budget = SBJRuntimeEvidenceBudget(nodes: 100, bytes: 10000)
		let read = try occurrence.read(declaration: root, budget: &budget)
		let pair = try #require(catalog.declaration(at: [.property("pair")])).primaryName
		let absent = try #require(catalog.declaration(at: [.property("absent")])).primaryName
		#expect(read.value == .object([pair: .object(["first": .signed(1), "second": .signed(2)]), absent: .null]))
		let numbers = try #require(catalog.declaration(at: [.property("numbers")]))
		let expanded = try #require(catalog.declaration(at: [.property("expanded")]))
		#expect(read.possessions[numbers.primaryName] == "3")
		#expect(read.possessions[expanded.primaryName] != nil)
		#expect(read.memberSummaries.contains { $0.relativePath == .init(keys: [expanded.primaryName]) })
		let collection = try #require(catalog.resolve(in: model, path: numbers.path).occurrences.first)
		let members = try collection.read(declaration: numbers, budget: &budget)
		#expect(members.collectionCount == 3)
		#expect(members.memberSummaries.map(\.relativePath) == (1...3).map { SBJResolvedKeyPath(components: [.ordinal($0)]) })
		let optional = try #require(catalog.declaration(at: [.property("absent")]))
		let missing = try #require(catalog.resolve(in: model, path: optional.path).occurrences.first)
		let missingRead = try missing.read(declaration: optional, budget: &budget)
		#expect(missingRead.value == .null)
		#expect(missingRead.collectionCount == nil)
	}
}

extension SBJSemanticAtomicReadTests {
	@Test func projectionSeparatesInformationFromAtomicity() throws {
		let model = SemanticReadFixture()
		let catalog = SBJStructuralSemanticCatalog(type: SemanticReadFixture.self)
		let navigation = SBJPathNavigation(catalog: catalog, source: .snapshot(model), limit: 100)
		var budget = SBJRuntimeEvidenceBudget(nodes: 1000, bytes: 100000)
		let root = try navigation.project(.init(keys: []), budget: &budget)
		#expect(!root.isAtomic)
		#expect(root.value == .notRequested)
		let pairName = try #require(catalog.declaration(at: [.property("pair")])).primaryName
		let pair = try navigation.project(.init(keys: [pairName]), information: [.summary, .value, .possessions], budget: &budget)
		#expect(pair.isAtomic)
		#expect(pair.value == .value(.object(["first": .signed(1), "second": .signed(2)])))
		#expect(pair.hasValue && pair.hasChildren)
		let first = try #require(catalog.declaration(at: [.property("pair"), .property("first")]))
		let child = try #require(pair.possessions?.first { $0.name == first.primaryName })
		#expect(child.value == .value(.signed(1)))
		let firstAddress = try #require(child.address)
		#expect(try navigation.locate(firstAddress).occurrence?.value as? Int == 1)
		let compact = try navigation.project(.init(keys: [pairName]), information: [.value, .possessions],
			maximumDepth: 1, descendantInformation: [], budget: &budget)
		#expect(compact.value == pair.value && compact.summary == nil)
		#expect(compact.possessions?.map(\.name) == pair.possessions?.map(\.name))
		#expect(compact.possessions?.allSatisfy { $0.value == .notRequested && $0.summary == nil } == true)
		let numbersName = try #require(catalog.declaration(at: [.property("numbers")])).primaryName
		let numbers = try navigation.project(.init(keys: [numbersName]), budget: &budget)
		let members = try #require(numbers.possessions)
		#expect(members.count == 3)
		for (index, member) in members.enumerated() {
			let address = try #require(member.address)
			#expect(address.components == [.key(numbersName), .ordinal(index + 1)])
			let located = try navigation.locate(address)
			#expect(located.occurrence?.value as? Int == index + 1)
		}
	}
}
