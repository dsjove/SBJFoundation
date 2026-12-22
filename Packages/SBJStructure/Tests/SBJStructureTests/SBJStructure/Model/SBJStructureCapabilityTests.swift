import SBJStructure
import Testing

struct SBJStructureCapabilityTests {
	@Test
	func independentlyDisablingCapabilitiesPreservesStructuralMetadataAndValidation() throws {
		let oven = SBJStructureSampleLiveOven()
		let root: Any = oven
		#expect(root is any SBJStructured)
		#expect(root is any SBJInvariantCheckable)
		#expect(!(root is any HasContentCheckable))
		#expect(!(root is any SBJStructuralComparable))
		#expect(!SBJStructuralCompare.equals(oven, oven))
		#expect(SBJStructureSampleLiveOven.propertyMetadata(for: \SBJStructureSampleLiveOven.temperature) != nil)
		#expect(SBJStructureSampleLiveOven.sbjDefaultValue() != nil)
		#expect(SBJContentCheck.hasContent(oven))
		#expect(!SBJContentCheck.containsEmptyContent(oven))
		#expect(!oven.sbjContainsEmptyContent())
		try SBJInvariantCheck.validate(oven, at: .root)

		oven.temperature = 251
		#expect(throws: SBJValidationError.self) {
			try SBJInvariantCheck.validate(oven, at: .root)
		}
		#expect(throws: SBJValidationError.self) {
			try SBJInvariantCheck.validate([oven], at: .root)
		}
	}

	@Test
	func contentWithoutComparisonIsStillMeaningful() {
		var note = SBJStructureSampleUncomparedNote()
		#expect(!note.hasContent)
		#expect(!((note as Any) is any SBJStructuralComparable))
		note.text = "Preheat the oven"
		#expect(note.hasContent)
		#expect(!SBJStructuralCompare.equals(note, note))
	}

	@Test
	func comparisonWithoutContentStillComparesStoredState() {
		let original = SBJStructureSampleInventoryCode()
		var other = original
		#expect(!((other as Any) is any HasContentCheckable))
		#expect(original.sbjStructuralEquals(other))
		other.code = "A"
		#expect(!original.sbjStructuralEquals(other))
		#expect(!SBJContentCheck.containsEmptyContent(original))
	}

	@Test
	func payloadEnumWithoutContentStillValidatesAndCompares() throws {
		let first = SBJStructureSampleOvenSelection.nutrition(.init(caloriesPerServing: 10, proteinGrams: 2))
		let second = SBJStructureSampleOvenSelection.nutrition(.init(caloriesPerServing: 11, proteinGrams: 2))
		#expect(!((first as Any) is any HasContentCheckable))
		#expect(first.sbjStructuralEquals(first))
		#expect(!first.sbjStructuralEquals(second))
		#expect(first.sbjActiveAssociatedChildren().count == 1)
		try SBJInvariantCheck.validate(first, at: .root)
		let invalid = SBJStructureSampleOvenSelection.nutrition(.init(caloriesPerServing: -1, proteinGrams: 2))
		#expect(throws: SBJValidationError.self) {
			try SBJInvariantCheck.validate(invalid, at: .root)
		}
	}

	@Test
	func plainEnumRetainsCaseDiscoveryWithoutComparison() {
		let mode = SBJStructureSampleOvenMode.baking
		#expect(!((mode as Any) is any SBJStructuralComparable))
		#expect(mode.sbjCaseName == "baking")
	}

	@Test
	func calculationCannotBeVerifiedWithoutComparison() throws {
		let note = SBJStructureSampleUncomparedNote()
		let method = try #require(SBJStructureSampleUncomparedNote.sbjMethods.first {
			$0.definition.sourceName == "textLength"
		})
		#expect(throws: SBJStructuralExecutionError.comparisonUnavailable) {
			_ = try method.invokingIsolated(on: note, arguments: [], isolation: .valueSemantic)
		}
	}
	@MainActor
	@Test
	func verifiedTransactionRejectsUnsupportedRootBeforeTransformation() async throws {
		let document = SBJStructuralDocument(
			id: "note",
			revision: 1,
			content: SBJStructureSampleUncomparedNote(),
			isolation: .valueSemantic,
			allowsEditing: true
		)
		let transaction = SBJStructuralTransaction(
			host: .init(
				read: { document },
				commit: { _, _ in Issue.record("Commit must not run") },
				authorize: { _ in .automatic }
			),
			options: .all
		)
		await #expect(throws: SBJStructuralTransactionError.unsupportedRoot) {
			_ = try await transaction.stage(expected: document.version, authorizeOperation: { true }) { value in
				Issue.record("Transformation must not run")
				return value
			}
		}
	}

}
