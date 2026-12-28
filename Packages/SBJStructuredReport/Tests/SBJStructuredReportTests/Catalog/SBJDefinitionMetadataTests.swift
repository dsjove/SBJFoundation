#if DEBUG
import Testing
import SBJStructure
@testable import SBJStructuredReport

@Test func reportDocumentsPropertyOverlayWithoutInstance() throws {
 let catalog = SBJDefinitionCatalog(SBJStructureSampleLiveCooking.self)
 let root = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleLiveCooking.self })
 guard case .structure(let fields) = root.content else { Issue.record("Expected structure"); return }
 let field = try #require(fields.first { $0.swiftIdentifier == "ovenTemperature" })
 #expect(field.assignment == .readOnly)
 let overlay = try #require(field.propertyOverlay)
 #expect(ObjectIdentifier(overlay.valueType) == ObjectIdentifier(Double.self))
 #expect(overlay.readSource == "observedTemperature")
 #expect(overlay.writeDestination == "targetTemperature")
 #expect(overlay.isWritable)
 let oven = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleOvenTemperature.self })
 #expect(oven.propertyOverlay != nil)
	#expect(!root.hasValue && root.hasChildren)
	#expect(field.hasValue && field.hasChildren && !field.isAtomic)
	#expect(oven.hasValue && oven.hasChildren && !oven.isAtomic)
	let projectedType = try #require(field.projectedValueType)
	#expect(ObjectIdentifier(projectedType) == ObjectIdentifier(Double.self))
 guard case .structure(let members) = oven.content else { Issue.record("Expected canonical structure"); return }
 #expect(members.contains { $0.swiftIdentifier == "observedTemperature" })
 #expect(members.first { $0.swiftIdentifier == "targetTemperature" }?.assignment == .referenceWritable)
}

@Test func reportRetainsMetadataExcludedFromEditors() throws {
	let catalog = SBJDefinitionCatalog(SBJStructureSampleModel.self)
	let fields = try recipeFields(in: catalog)
	let hidden = try #require(fields.first { $0.swiftIdentifier == "importSource" })
	#expect(hidden.isPresentationExcluded)
	let garnish = try #require(fields.first { $0.swiftIdentifier == "garnish" })
	let declared = SBJStructureSampleModel.garnishNomenclature
	#expect(garnish.info?.aliases == declared.aliases)
	#expect(garnish.primaryName == declared.title)
	let servings = try #require(fields.first { $0.swiftIdentifier == "servings" })
	#expect(!servings.constraints.isEmpty)
}

@Test func reportIncludesComputedWithoutEvaluatingInstance() throws {
	// Shared static edge sample supplies a deliberately non-evaluable getter,
	// immutable storage and an excluded declaration not present in the recipe.
	let catalog = SBJDefinitionCatalog(SBJStructureSampleEdgeModel.self)
	let root = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleEdgeModel.self })
	guard case .structure(let fields) = root.content else {
		Issue.record("Expected structure definition")
		return
	}
	let computed = try #require(fields.first { $0.swiftIdentifier == "computed" })
	#expect(computed.isComputed)
	#expect(computed.access == .readOnly)
	#expect(fields.first { $0.swiftIdentifier == "fixed" }?.access == .readOnly)
	#expect(!fields.contains { $0.swiftIdentifier == "excluded" })
}

@Test func catalogBuilderDeduplicatesRegisteredTypes() {
	var builder = SBJDefinitionCatalog.Builder()
	builder.add(SBJStructureSampleModel.self)
	builder.add(SBJStructureSampleModel.self)
	let catalog = builder.build()
	#expect(catalog.types.filter { $0.swiftType == SBJStructureSampleModel.self }.count == 1)
}

@Test func catalogSortingPreservesDeclarationMetadata() throws {
	let original = SBJDefinitionCatalog(SBJStructureSampleModel.self)
	let alphabetical = original.sorted(using: .init(propertySort: .alphabetical))
	let declaration = alphabetical.sorted(using: .init(propertySort: .declaration))
	let fields = try recipeFields(in: declaration)
	#expect(fields.map(\.declarationIndex) == fields.map(\.declarationIndex).sorted())
	let originalFields = try recipeFields(in: original)
	#expect(fields.map(\.swiftIdentifier) == originalFields.map(\.swiftIdentifier))
	#expect(fields.contains { $0.swiftIdentifier == "totalMinutes" && $0.isComputed })
}

@Test func catalogDiscoversNestedTypesAndPayloadsWithoutInstances() throws {
	let catalog = SBJDefinitionCatalog(SBJStructureSampleModel.self)
	#expect(catalog.types.filter { $0.swiftType == SBJStructureSampleIngredient.self }.count == 1)
	#expect(catalog.types.filter { $0.swiftType == SBJStructureSampleCookingStage.self }.count == 1)
	let choice = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleCookingMethod.self })
	guard case .enumeration(let cases) = choice.content else {
		Issue.record("Expected cooking method definition")
		return
	}
	let configured = try #require(cases.first { $0.swiftIdentifier == "configured" })
	#expect(configured.payloads.count == 1)
	#expect(configured.payloads.first.map { ObjectIdentifier($0.declaredType) } == ObjectIdentifier(SBJStructureSampleCookingStage.self))
}

@Test func atomicDefinitionRetainsBusinessRuleMembers() throws {
	let catalog = SBJDefinitionCatalog(SBJStructureSampleModel.self)
	let root = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleModel.self })
	#expect(!root.isAtomic)
	let unit = try #require(catalog.types.first { $0.swiftType == UnitValue<VolumeUnit>.self })
	#expect(unit.isAtomic && unit.hasValue && unit.hasChildren)
	guard case .structure(let fields) = unit.content else {
		Issue.record("Expected canonical measurement definition")
		return
	}
	#expect(Set(fields.map(\.swiftIdentifier)) == Set(["value", "unit"]))
	let sorted = catalog.sorted(using: .init(propertySort: .alphabetical))
	#expect(sorted.types.first { $0.swiftType == UnitValue<VolumeUnit>.self }?.isAtomic == true)
}

@Test func reportTraversalOptionsFilterFieldsAndPreserveOrdinals() throws {
	let traversalOptions = SBJTraversalOptions.editor.subtracting(.computed)
	let original = SBJDefinitionCatalog(SBJStructureSampleModel.self)
	let catalog = SBJDefinitionCatalog(SBJStructureSampleModel.self, traversalOptions: traversalOptions)
	let fields = try recipeFields(in: catalog)
	let all = try recipeFields(in: original)
	#expect(!fields.isEmpty)
	#expect(!fields.contains { $0.isComputed || $0.isPresentationExcluded })
	#expect(fields.contains { $0.swiftIdentifier == "servings" })
	#expect(!fields.contains { $0.swiftIdentifier == "importSource" })
	for field in fields {
		#expect(all.first { $0.swiftIdentifier == field.swiftIdentifier }?.declarationIndex == field.declarationIndex)
	}
	#expect(catalog.sorted(using: .init()).traversalOptions == traversalOptions)
}

@SBJStructure
private struct ReportAtomicityFixture {
    @SBJFieldPresentation(atomic: false) var expanded = ReportAtomicValue()
    @SBJFieldPresentation(atomic: true) var collapsed = ReportAtomicityCompound()
}
@SBJStructure(atomic: true)
private struct ReportAtomicValue { var amount = 1 }
@SBJStructure
private struct ReportAtomicityCompound { var amount = 1 }

@Test func reportShowsContextualAtomicityWithoutHidingDefinitions() throws {
    let catalog = SBJDefinitionCatalog(ReportAtomicityFixture.self)
    let root = try #require(catalog.types.first { $0.swiftType == ReportAtomicityFixture.self })
    guard case .structure(let fields) = root.content else { Issue.record("Expected structure"); return }
    let expanded = try #require(fields.first { $0.swiftIdentifier == "expanded" })
    let collapsed = try #require(fields.first { $0.swiftIdentifier == "collapsed" })
    #expect(expanded.atomicityOverride == false)
    #expect(!expanded.isAtomic && !expanded.hasValue && expanded.hasChildren)
    #expect(collapsed.atomicityOverride == true)
    #expect(collapsed.isAtomic && collapsed.hasValue && collapsed.hasChildren)
    #expect(catalog.types.contains { $0.swiftType == ReportAtomicityCompound.self })
}

private func recipeFields(in catalog: SBJDefinitionCatalog) throws -> [SBJDefinitionProperty] {
	let root = try #require(catalog.types.first { $0.swiftType == SBJStructureSampleModel.self })
	guard case .structure(let fields) = root.content else {
		Issue.record("Expected recipe structure")
		return []
	}
	return fields
}
#endif
