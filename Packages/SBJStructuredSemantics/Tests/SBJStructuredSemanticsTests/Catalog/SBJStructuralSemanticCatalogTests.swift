#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredSemantics

struct SBJStructuralSemanticCatalogTests {
	@Test func emptyCollectionsStillExposeDeclaredPaths() throws {
		var recipe = SBJStructureSampleModel()
		recipe.pantryByID = [:]
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
		let path: SBJDeclarationPath = [.property("pantryByID"), .member, .dictionaryValue, .property("name")]
		let declaration = try #require(catalog.declaration(at: path))
		let owner = try #require(catalog.declaration(at: [.property("pantryByID")]))
		#expect(declaration.vocabulary.contains(owner.primaryName))
		#expect(declaration.vocabulary.contains(declaration.primaryName))
		#expect(catalog.resolve(in: recipe, path: path).occurrences.isEmpty)
		#expect(catalog.declaration(at: [.property("optionalGarnish"), .optionalMember, .property("name")]) != nil)
		let ranked = catalog.ranked(limit: 1) { $0.path == path ? 1 : 0 }
		#expect(ranked.first?.declaration.path == path)
		#expect(catalog.ranked(limit: 10) { _ in .nan }.isEmpty)
	}

	@Test func zeroResultLimitDistinguishesTruncationFromAbsence() {
		var recipe = SBJStructureSampleModel()
		recipe.ingredients = [SBJStructureSampleIngredient(name: "Parsley")]
		let catalog = SBJStructuralSemanticCatalog(
			type: SBJStructureSampleModel.self,
			options: .all,
			maximumDepth: 64,
			branch: []
		)
		let path: SBJDeclarationPath = [.property("ingredients"), .member]
		let populated = catalog.resolve(in: recipe, path: path, limit: 0, matchingMember: { _ in true })
		#expect(populated.occurrences.isEmpty)
		#expect(populated.truncated)

		let filtered = catalog.resolve(in: recipe, path: path, limit: 0, matchingMember: { _ in false })
		#expect(filtered.occurrences.isEmpty)
		#expect(!filtered.truncated)

		let invalid = catalog.resolve(in: recipe, path: path, limit: -1, matchingMember: { _ in true })
		#expect(invalid.occurrences.isEmpty)
		#expect(!invalid.truncated)

		recipe.ingredients = []
		let empty = catalog.resolve(in: recipe, path: path, limit: 0, matchingMember: { _ in true })
		#expect(empty.occurrences.isEmpty)
		#expect(!empty.truncated)
	}

	@Test func catalogPreservesCanonicalOwnershipOrderAndBranchProjection() {
		let type = SBJStructureSampleModel.self
		let catalog = SBJStructuralSemanticCatalog(type: type)
		let properties = SBJStructuralTraversal.definition(of: type, options: .all)
		let rootPaths: [SBJDeclarationPath] = properties.map { [.property($0.sourceName)] }
		let paths = catalog.declarations.map(\.path)
		#expect(paths.filter { $0.count == 1 } == rootPaths)
		// An owner's declarations remain contiguous before its next sibling.
		let expected: [SBJDeclarationPath] = [[]] + rootPaths.flatMap { prefix in
			paths.filter { $0.starts(with: prefix) }
		}
		#expect(paths == expected)

		let prefix: SBJDeclarationPath = [.property("garnish")]
		let branch = SBJStructuralSemanticCatalog(type: type, branch: prefix)
		#expect(branch.declarations.map(\.path) == paths.filter { $0.starts(with: prefix) })
		#expect(!branch.branchTruncated)
	}

	@Test func depthLimitIsExplicit() {
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, maximumDepth: 0)
		#expect(catalog.declarations.count == 1)
		#expect(catalog.declarations[0].truncated)
	}

	@Test func metadataAndBranch() throws {
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleEdgeModel.self)
		let fixed = try #require(catalog.declaration(at: [.property("fixed")]))
		#expect(!fixed.isWritable && fixed.declaredType == String.self)
		let amount = try #require(catalog.declaration(at: [.property("rank")]))
		#expect(SBJConstraintProjection(amount.constraints).integerRange == 1...20)
		let key = try #require(catalog.declaration(at: [.property("lookup"), .member, .dictionaryKey]))
		let value = try #require(catalog.declaration(at: [.property("lookup"), .member, .dictionaryValue]))
		#expect(!key.isWritable && !key.constraints.isEmpty)
		#expect(value.isWritable && !value.constraints.isEmpty)
		let recipeCatalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
		let distance = try #require(recipeCatalog.declaration(at: [.property("panDepth")]))
		#expect(distance.kind == .optional && distance.optionalDepth == 1)
		let atomic = try #require(recipeCatalog.declaration(at: distance.path + [.optionalMember]))
		#expect(atomic.isAtomic && atomic.hasValue && atomic.hasChildren)
		#expect(!recipeCatalog.descendants(of: atomic.path).isEmpty)
		let branchPath: SBJDeclarationPath = [.property("garnish"), .optionalMember, .property("name")]
		let branch = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self, branch: branchPath)
		let name = try #require(branch.declaration(at: branchPath))
		#expect(branch.declarations.count == 1)
		#expect(name.vocabulary.contains("Topping"))
		#expect(!name.localVocabulary.contains("Topping"))
	}

	@Test func resolutionUsesExistingMutationLocations() throws {
		let recipe = SBJStructureSampleModel()
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
		let path: SBJDeclarationPath = [.property("pantryByID"), .member, .dictionaryValue, .property("quantity")]
		#expect(catalog.resolve(in: recipe, path: path, limit: 1).truncated)
		let resolved = catalog.resolve(in: recipe, path: path) { $0.dictionaryKey as? String == "stock-001" }
		#expect(resolved.occurrences.count == 1)
		let occurrence = try #require(resolved.occurrences.first)
		#expect(occurrence.value as? Decimal == recipe.pantryByID["stock-001"]?.quantity)
		#expect(occurrence.isWritable)
		let location = try #require(occurrence.locationPath)
		let changed = try SBJStructuralMutation.replacing(recipe, at: location[...], with: Decimal(9))
		#expect(changed.pantryByID["stock-001"]?.quantity == 9)
		#expect(changed.pantryByID["stock-002"]?.quantity == recipe.pantryByID["stock-002"]?.quantity)
		let key = catalog.resolve(in: recipe, path: [.property("pantryByID"), .member, .dictionaryKey]) { $0.dictionaryKey as? String == "stock-001" }
		#expect(key.occurrences.first?.value as? String == "stock-001")
		#expect(key.occurrences.first?.locationPath == nil)
		#expect(catalog.resolve(in: recipe, path: [.property("optionalGarnish")]).occurrences.count == 1)
		#expect(catalog.resolve(in: recipe, path: [.property("optionalGarnish"), .property("name")]).occurrences.isEmpty)
	}

	@Test func enumCasesAndRecursiveTermination() throws {
		let recursive = SBJStructuralSemanticCatalog(type: SBJStructureSampleRecursiveChoice.self)
		let root = try #require(recursive.declaration(at: []))
		#expect(root.cases.map(\.sourceName) == ["end", "nested"])
		let nested: SBJDeclarationPath = [.enumPayload(caseName: "nested", name: "Value")]
		let child = try #require(recursive.declaration(at: nested))
		#expect(child.declaredType == SBJStructureSampleRecursiveChoice.self && child.truncated)
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleEdgeChoice.self)
		let path: SBJDeclarationPath = [.enumPayload(caseName: "absent", name: "Item"), .property("name")]
		#expect(catalog.declaration(at: path) != nil)
		#expect(catalog.resolve(in: SBJStructureSampleEdgeChoice.none, path: path).occurrences.isEmpty)
		let item = SBJStructureSampleEdgeItem(name: "Selected item")
		#expect(catalog.resolve(in: SBJStructureSampleEdgeChoice.absent(item: item), path: path).occurrences.first?.value as? String == item.name)
	}

	@Test func semanticNamesAndTypedIdentity() throws {
		var recipe = SBJStructureSampleModel()
		let a = SBJStructureSampleIngredient(name: "Parsley")
		let b = SBJStructureSampleIngredient(name: "Parsley")
		recipe.ingredients = [a, b]
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
		let ingredients: SBJDeclarationPath = [.property("ingredients"), .member]
		let matches = catalog.resolve(in: recipe, path: ingredients) { $0.semanticKey == a.name }.occurrences
		#expect(matches.count == 2)
		#expect(Set(matches.map(\.identityPath)).count == 2)
		#expect(matches.allSatisfy { !$0.isPositional })
		recipe.ingredients.reverse()
		let moved = catalog.resolve(in: recipe, path: ingredients).occurrences
		#expect(moved.last?.identityPath == matches.first?.identityPath)
		#expect(moved.last?.locationPath != matches.first?.locationPath)
		#expect(catalog.resolve(in: recipe, path: [.property("pantryByID"), .member, .dictionaryValue]) { $0.semanticKey == "Olive oil" }.occurrences.count == 2)
		#expect(catalog.resolve(in: recipe, path: [.property("pantryByKey"), .member, .dictionaryValue]).occurrences.first?.members.last?.semanticKey == "reserve")
		#expect(catalog.resolve(in: recipe, path: [.property("garnishChoices"), .member]) { $0.semanticKey == "Parsley" }.occurrences.count == 2)
		recipe.garnish = a
		let garnish: SBJDeclarationPath = [.property("garnish")]
		#expect(catalog.resolve(in: recipe, path: garnish).occurrences.first?.collectionCount == 1)
		#expect(catalog.resolve(in: recipe, path: garnish + [.optionalMember, .property("name")]) { $0.semanticKey == a.name }.occurrences.first?.value as? String == a.name)
		#expect(catalog.resolve(in: recipe, path: garnish + [.property("name")]).occurrences.first?.value as? String == a.name)
		#expect(catalog.resolve(in: recipe, path: garnish + [.optionalMember]) { $0.semanticKey == "Not the garnish" }.occurrences.isEmpty)
		let wrapped = try #require(catalog.resolve(in: recipe, path: garnish + [.optionalMember]).occurrences.first)
		let location = try #require(wrapped.locationPath)
		#expect(wrapped.isWritable)
		let replaced = try SBJStructuralMutation.replacing(recipe, at: location[...], with: b)
		#expect(replaced.garnish?.id == b.id)
		recipe.garnish = nil
		#expect(catalog.resolve(in: recipe, path: garnish).occurrences.first?.collectionCount == 0)
		#expect(catalog.resolve(in: recipe, path: garnish + [.optionalMember]).occurrences.isEmpty)
	}

	@Test func immutableLinksPreserveReferenceAssignment() throws {
		let model = SBJStructureSampleReferenceAccess()
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleReferenceAccess.self)
		let immutablePaths: [SBJDeclarationPath] = [
			[.property("reference")],
			[.property("optionalReference")],
			[.property("references")],
			[.property("references"), .member],
			[.property("fixed"), .property("rank")]
		]
		for path in immutablePaths {
			let declaration = try #require(catalog.declaration(at: path))
			#expect(!declaration.isWritable)
		}
		let paths: [SBJDeclarationPath] = [
			[.property("reference"), .property("quantity")],
			[.property("optionalReference"), .optionalMember, .property("quantity")],
			[.property("references"), .member, .property("quantity")],
			[.property("mapping"), .member, .dictionaryValue, .property("quantity")]
		]
		for path in paths {
			let declaration = try #require(catalog.declaration(at: path))
			#expect(declaration.isWritable && declaration.supportsProjectedAssignment)
			let occurrence = try #require(catalog.resolve(in: model, path: path).occurrences.first)
			#expect(occurrence.isWritable)
			let location = try #require(occurrence.locationPath)
			let updated = try SBJStructuralMutation.replacing(model, at: location[...], with: 9)
			#expect(catalog.resolve(in: updated, path: path).occurrences.first?.value as? Int == 9)
		}
	}

	@Test func nestedCollectionCounts() {
		var recipe = SBJStructureSampleModel()
		let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
		let optional: SBJDeclarationPath = [.property("optionalIngredientBatch")]
		recipe.optionalIngredientBatch = nil
		#expect(catalog.resolve(in: recipe, path: optional).occurrences.first?.collectionCount == 0)
		recipe.optionalIngredientBatch = []
		#expect(catalog.resolve(in: recipe, path: optional).occurrences.first?.collectionCount == 1)
		#expect(catalog.resolve(in: recipe, path: optional + [.optionalMember]).occurrences.first?.collectionCount == 0)
		let batches: SBJDeclarationPath = [.property("ingredientBatches")]
		#expect(catalog.resolve(in: recipe, path: batches + [.member]).occurrences.compactMap(\.collectionCount) == recipe.ingredientBatches.map(\.count))
		#expect(catalog.resolve(in: recipe, path: batches + [.member, .member, .property("name")]).occurrences.first?.value as? String == recipe.ingredientBatches.first?.first?.name)
		let nested: Int?? = .some(nil)
		let optionalCatalog = SBJStructuralSemanticCatalog(type: Int??.self)
		#expect(optionalCatalog.resolve(in: nested as Any, path: []).occurrences.first?.collectionCount == 1)
		#expect(optionalCatalog.resolve(in: nested as Any, path: [.optionalMember]).occurrences.first?.collectionCount == 0)
	}
}
#endif
