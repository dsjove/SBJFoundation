import Foundation
import Observation
import os
import SBJLocalization
import SBJStructure
import Testing

struct SBJReferenceStructureTests {
	@Test
	func defaultConstructionProducesSeparateEquivalentInstances() throws {
		let first = try #require(SBJStructureSampleReferencePantry.sbjDefaultValue())
		let second = try #require(SBJStructureSampleReferencePantry.sbjDefaultValue())
		#expect(first !== second)
		#expect(first.sbjStructuralEquals(second))
		#expect(SBJStructuralCompare.equals(first, second))
		#expect(first.quantity == 4)

		second.transientCount = 3
		#expect(first.sbjStructuralEquals(second))
		second.reviseInventory()
		#expect(!first.sbjStructuralEquals(second))
	}

	@Test
	func runtimeAndSourceConstructionUseExistingModelContract() throws {
		let value = try SBJRuntimeConstruction.construct(
			SBJStructureSampleReferenceIngredient.self,
			fromJSON: Data(#"{"quantity":7}"#.utf8)
		)
		#expect(value.quantity == 7)
		#expect(SBJStructureSampleReferenceIngredient.sbjSwiftInitializerParameters.map(\.propertyName) == ["quantity"])
		let source = SBJSwiftEncoder().expression(for: value, nested: false)
		#expect(source.contains("SBJStructureSampleReferenceIngredient"))
		#expect(source.contains("quantity: 7"))
	}

	@Test
	func genericMetadataUsesOriginalReferenceAndExtensionNomenclature() throws {
		var pantry = SBJStructureSampleReferencePantry(quantity: 4)
		let identity = pantry
		let quantity = try #require(SBJStructureSampleReferencePantry.propertyMetadata(for: \SBJStructureSampleReferencePantry.quantity))
		#expect(quantity.info?.aliases == ["Stock"])
		#expect(quantity.access == .readWrite)
		#expect(!quantity.constraints.isEmpty)
		#expect(SBJStructureSampleReferencePantry.propertyMetadata(for: \SBJStructureSampleReferencePantry.adjustmentCount)?.access == .readOnly)

		let doubled = try #require(SBJStructureSampleReferencePantry.propertyMetadata(for: \SBJStructureSampleReferencePantry.doubledQuantity)?.mutableProperty())
		#expect(doubled.setValue(16, in: &pantry))
		#expect(pantry === identity)
		#expect(identity.quantity == 8)
		#expect(!doubled.setValue("invalid", in: &pantry))
		try pantry.invariant(at: .root)
		pantry.quantity = 21
		#expect(throws: (any Error).self) { try pantry.invariant(at: .root) }
	}

	@Test
	func methodInvocationRetainsReceiverIdentity() throws {
		let pantry = SBJStructureSampleReferencePantry(quantity: 4)
		let method = try #require(SBJStructureSampleReferencePantry.sbjMethods.first {
			$0.definition.sourceName == "adjust"
		})
		let result = try method.invoking(on: pantry, arguments: [2])
		#expect(result.receiver === pantry)
		#expect(pantry.quantity == 6)
		#expect(pantry.adjustmentCount == 1)
	}

	@Test
	func comparisonsAndTraversalTerminateOnReferenceCycles() throws {
		let first = SBJStructureSampleReferencePantry(quantity: 4)
		let second = SBJStructureSampleReferencePantry(quantity: 4)
		first.relatedPantry = first
		second.relatedPantry = second
		defer {
			first.relatedPantry = nil
			second.relatedPantry = nil
		}
		#expect(first.sbjStructuralEquals(second))
		#expect(SBJStructuralCompare.equals(first, second))
		try first.invariant(at: .root)
		#expect(first.hasContent)
		#expect(SBJStructuralTraversal.descendants(in: first, options: .all).count < 20)
		#expect(first.sbjReferencedContentOccurrences().isEmpty)
		second.quantity = 5
		#expect(!first.sbjStructuralEquals(second))
	}

	@Test
	func aliasedClassCannotBeAnIsolatedSnapshot() {
		let pantry = SBJStructureSampleReferencePantry(quantity: 4)
		#expect(throws: SBJStructuralIsolationError.sharedReferenceRoot) {
			_ = try SBJStructuralIsolation<SBJStructureSampleReferencePantry>.valueSemantic.snapshot(of: pantry)
		}
	}

	@MainActor
	@Test
	func observableModelUsesTheSameStructuralContracts() throws {
		var oven = try #require(SBJStructureSampleObservableOven.sbjDefaultValue())
		let other = try #require(SBJStructureSampleObservableOven.sbjDefaultValue())
		#expect(oven !== other)
		#expect(oven.sbjStructuralEquals(other))

		let metadata = try #require(SBJStructureSampleObservableOven.propertyMetadata(for: \SBJStructureSampleObservableOven.temperature))
		let writable = try #require(metadata.mutableProperty())
		let observed = OSAllocatedUnfairLock(initialState: false)
		withObservationTracking {
			_ = metadata.value(in: oven)
		} onChange: {
			observed.withLock { $0 = true }
		}
		#expect(writable.setValue(200, in: &oven))
		#expect(observed.withLock { $0 })
		#expect(oven.requestCount == 1)
		#expect(!oven.sbjStructuralEquals(other))

		let method = try #require(SBJStructureSampleObservableOven.sbjMethods.first { $0.definition.sourceName == "turnOff" })
		#expect(method.definition.effect == .externalCommand)
		let result = try method.invoking(on: oven, arguments: [])
		#expect(result.receiver === oven)
		#expect(oven.temperature == 0)
	}
}
