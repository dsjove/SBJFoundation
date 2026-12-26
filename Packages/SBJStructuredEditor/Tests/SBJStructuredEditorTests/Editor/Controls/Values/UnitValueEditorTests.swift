import Foundation
#if !os(tvOS) && !os(watchOS)
import SwiftUI
#endif
import Testing
@testable import SBJStructuredEditor
import SBJStructure

@Suite("Unit value editor integration")
struct UnitValueEditorTests {
#if !os(watch)
	@Test func unitValueIsAStockTypedEditorValue() {
		func requireTypedEditorValue<T: SBJTypedEditorValue>(_: T.Type) {}
		requireTypedEditorValue(UnitValue<LengthUnit>.self)
		requireTypedEditorValue(UnitValue<MassUnit>.self)
		requireTypedEditorValue(UnitValue<VolumeUnit>.self)
		requireTypedEditorValue(UnitValue<DurationUnit>.self)
	}
#endif
}

@SBJStructure
private struct UnitValueEditorFixture: Codable {
	@SBJUnitValue(min: 0, defaultUnit: LengthUnit.foot)
	var length = UnitValue<LengthUnit>(5, unit: .foot)

	@SBJUnitValue(min: 0, defaultUnit: VolumeUnit.cup)
	var optionalVolume: UnitValue<VolumeUnit>? = .init(1, unit: .cup)
}

extension UnitValueEditorTests {
	@Test func unitValueMinimumAnnotationParticipatesInGeneratedInvariant() throws {
		try UnitValueEditorFixture().invariant(at: \UnitValueEditorFixture.self)
		#expect(throws: SBJValidationError.self) {
			try UnitValueEditorFixture(length: .init(-1, unit: .foot))
				.invariant(at: \UnitValueEditorFixture.self)
		}
	}

#if !os(watch)
	@MainActor
	@Test func structuredEditorRecognizesUnitValuesWithoutCustomRegistry() {
		let issues = SBJEditorDiagnostics.issues(for: UnitValueEditorFixture())
		#expect(issues.isEmpty)
		#expect(SBJStructuralFieldProjection.fields(of: UnitValueEditorFixture.self).map(\.name) == ["Length", "Optional Volume"])
	}
#endif
}


#if !os(tvOS) && !os(watchOS)
extension UnitValueEditorTests {
	@MainActor
	@Test func unitValueRetainsAtomicPresentationAndComponents() {
		// Atomic presentation does not remove canonical structural children.
		@MainActor func expectProjection<Value>(_ value: Value, components: [String]) {
			let context = SBJEditTraversalContext.root
			let children = SBJEditorValueTraversal.children(of: value, context: context)
			let expected = components.map { context.itemIdentifier.appending($0) }
			#expect(children.map(\.id) == expected)

			let node = SBJEditorValueTraversal.boundNode(
				named: "Height", binding: .constant(value), context: context, registry: .init()
			)
			#expect(node.valueCapabilities?.isAtomic == true)
			#expect(node.hasValue && node.hasChildren && node.isDisclosure)
			#expect(node.context.branch.componentDisclosure)
			#expect(node.children().map(\.id) == expected)

			let presentation = SBJEditorPresentationModel(expansionOptions: .sessionOnly)
			#expect(sbjEditorRows(roots: [node], presentationModel: presentation).map(\.id) == [node.id])
			presentation.setUserExpansion(true, for: node.id, search: false)
			#expect(sbjEditorRows(roots: [node], presentationModel: presentation).map(\.id) == [node.id] + expected)
			presentation.setUserExpansion(false, for: node.id, search: false)
			#expect(sbjEditorRows(roots: [node], presentationModel: presentation).map(\.id) == [node.id])
		}

		let height = UnitValue<LengthUnit>(5.9, unit: .foot)
		let optionalHeight: UnitValue<LengthUnit>? = height
		let absentHeight: UnitValue<LengthUnit>? = nil
		expectProjection(height, components: ["property:value"])
		expectProjection(optionalHeight, components: ["property:value"])
		expectProjection(absentHeight, components: [])

		// The editor's writable traversal excludes the immutable unit member;
		// structural inspection can still expose it.
		let inspection = SBJEditTraversalContext.root.withBranch(.init(traversalOptions: .all))
		let children = SBJEditorValueTraversal.children(of: height, context: inspection)
		#expect(children.map(\.id) == [
			inspection.itemIdentifier.appending("property:value"),
			inspection.itemIdentifier.appending("property:unit")
		])
	}
}
#endif
