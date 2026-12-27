import Foundation
import Testing
@testable import SBJStructure

@SBJStructure
private struct RuntimeConstructMutable: Codable {
	var hitPoints: Int = 10
	var label: String = "Default"
}

@SBJStructureExtension
extension RuntimeConstructMutable {
	static let hitPointsNomenclature = SBJNomenclature(
		title: "Hit Points", aliases: ["HP"]
	)
}

@SBJStructure
private struct RuntimeConstructImmutable: Codable {
	let id: Int
	let name: String
}

@Test func runtimeConstructionUsesDefaultsAndMemberAliases() throws {
	let json = Data(#"{"HP": 23}"#.utf8)
	let result = try SBJRuntimeConstruction.construct(RuntimeConstructMutable.self, fromJSON: json)
	#expect(result.hitPoints == 23)
	#expect(result.label == "Default")
}

@Test func runtimeConstructionBuildsImmutableModelsThroughCodable() throws {
	let json = Data(#"{"id": 3, "name": "Created"}"#.utf8)
	let result = try SBJRuntimeConstruction.construct(RuntimeConstructImmutable.self, fromJSON: json)
	#expect(result.id == 3)
	#expect(result.name == "Created")
}

@Test func runtimeConstructionRejectsUnrecognizedAndDuplicateNames() throws {
	#expect(throws: SBJRuntimeConstruction.Failure.self) {
		_ = try SBJRuntimeConstruction.construct(
			RuntimeConstructMutable.self, fromJSON: Data(#"{"nonexistent": 1}"#.utf8)
		)
	}
	#expect(throws: SBJRuntimeConstruction.Failure.self) {
		_ = try SBJRuntimeConstruction.construct(
			RuntimeConstructMutable.self, fromJSON: Data(#"{"HP": 1, "hitPoints": 2}"#.utf8)
		)
	}
}

@Test func runtimeConstructionRejectsMissingRequiredImmutableMembers() throws {
	#expect(throws: DecodingError.self) {
		_ = try SBJRuntimeConstruction.construct(
			RuntimeConstructImmutable.self, fromJSON: Data(#"{"id": 3}"#.utf8)
		)
	}
}

@Test func runtimeConstructionWorksThroughCollectionElementParser() throws {
	let value = try [RuntimeConstructMutable]().sbjParseCollectionScalar(
		#"{"HP": 18}"#, role: .element
	)
	let constructed = try #require(value as? RuntimeConstructMutable)
	#expect(constructed.hitPoints == 18)
	#expect(constructed.label == "Default")
}

@Test func runtimeConstructionRejectsInvalidFieldValue() throws {
	#expect(throws: SBJRuntimeConstruction.Failure.self) {
		_ = try SBJRuntimeConstruction.construct(
			RuntimeConstructMutable.self, fromJSON: Data(#"{"hitPoints": "not an integer"}"#.utf8)
		)
	}
}


/// A new application value can participate through a standard protocol alone.
private struct RuntimeConstructLiteral: LosslessStringConvertible, Equatable {
	let description: String

	init?(_ description: String) {
		guard description.hasPrefix("batch:"), description.count > "batch:".count else { return nil }
		self.description = description
	}
}

private struct RuntimeConstructCodedValue: Codable, Equatable {
	let code: String
	private enum CodingKeys: String, CodingKey { case code = "code_id" }
}

private struct RuntimeConstructDecodedEnvelope: Decodable {
	let value: RuntimeConstructCodedValue

	init(from decoder: any Decoder) throws {
		guard let value = try SBJRuntimeConstruction.constructValue(
			RuntimeConstructCodedValue.self, from: decoder
		) as? RuntimeConstructCodedValue else {
			throw SBJRuntimeConstruction.Failure.decodingFailed
		}
		self.value = value
	}
}

private struct RuntimeConstructUnsupportedValue {}

@Test func runtimeLiteralUsesTheSelectedTypeWithoutATypeRegistry() throws {
	let literal = "75"
	#expect(try SBJRuntimeConstruction.constructValue(Double.self, fromLiteral: literal) as? Double == 75)
	#expect(try SBJRuntimeConstruction.constructValue(UInt8.self, fromLiteral: literal) as? UInt8 == 75)
	#expect(try SBJRuntimeConstruction.constructValue(String.self, fromLiteral: literal) as? String == literal)
	#expect(try SBJRuntimeConstruction.constructValue(Bool.self, fromLiteral: "true") as? Bool == true)
	#expect(try SBJRuntimeConstruction.constructValue(String.self, fromLiteral: "  literal  ") as? String == "  literal  ")
	let fullPrecision = String(UInt64.max)
	#expect(try SBJRuntimeConstruction.constructValue(UInt64.self, fromLiteral: fullPrecision) as? UInt64 == UInt64.max)
	let applicationValue = try #require(RuntimeConstructLiteral("batch:ABC"))
	#expect(try SBJRuntimeConstruction.constructValue(
		RuntimeConstructLiteral.self, fromLiteral: applicationValue.description
	) as? RuntimeConstructLiteral == applicationValue)
	#expect(try [RuntimeConstructLiteral]().sbjParseCollectionScalar(
		"batch:ABC", role: .element
	) as? RuntimeConstructLiteral == applicationValue)
}

@Test func runtimeLiteralRejectsUnsupportedTypesAndInvalidValues() throws {
	#expect(throws: SBJRuntimeConstruction.Failure.notLosslesslyStringConvertible) {
		_ = try SBJRuntimeConstruction.constructValue(RuntimeConstructUnsupportedValue.self, fromLiteral: "75")
	}
	#expect(throws: SBJRuntimeConstruction.Failure.invalidLiteral) {
		_ = try SBJRuntimeConstruction.constructValue(UInt8.self, fromLiteral: "256")
	}
	#expect(throws: SBJRuntimeConstruction.Failure.invalidLiteral) {
		_ = try SBJRuntimeConstruction.constructValue(RuntimeConstructLiteral.self, fromLiteral: "BATCH:ABC")
	}
	for literal in ["nan", "inf"] {
		#expect(throws: SBJRuntimeConstruction.Failure.nonfiniteValue) {
			_ = try SBJRuntimeConstruction.constructValue(Double.self, fromLiteral: literal)
		}
	}
	#expect(throws: SBJStructuralCollectionOperationError.typeMismatch) {
		_ = try SBJCollectionScalar.parse("inf", as: Double.self)
	}
	#expect(try SBJCollectionScalar.parse("  75  ", as: UInt8.self) as? UInt8 == 75)
	#expect(try SBJCollectionScalar.parse("  text  ", as: String.self) as? String == "  text  ")
}

@Test func runtimeDecodingUsesTheDeclaredCodableRepresentation() throws {
	let data = Data(#"{"code_id":"batch:ABC"}"#.utf8)
	let decoded = try SBJRuntimeConstruction.constructValue(RuntimeConstructCodedValue.self, fromJSON: data)
	#expect((decoded as? RuntimeConstructCodedValue)?.code == "batch:ABC")
	// The decoder entry point is independent of JSONDecoder's byte API.
	let envelope = try JSONDecoder().decode(RuntimeConstructDecodedEnvelope.self, from: data)
	#expect(envelope.value.code == "batch:ABC")
	#expect(throws: SBJRuntimeConstruction.Failure.notDecodable) {
		_ = try SBJRuntimeConstruction.constructValue(RuntimeConstructUnsupportedValue.self, fromJSON: data)
	}
	#expect(throws: DecodingError.self) {
		_ = try SBJRuntimeConstruction.constructValue(RuntimeConstructCodedValue.self, fromJSON: Data("75".utf8))
	}
	#expect(try SBJRuntimeConstruction.constructValue(UInt64.self, fromJSON: Data(String(UInt64.max).utf8)) as? UInt64 == UInt64.max)
	let empty = try SBJRuntimeConstruction.constructValue(Int?.self, fromJSON: Data("null".utf8))
	#expect(ObjectIdentifier(type(of: empty)) == ObjectIdentifier(Int?.self))
	#expect((empty as? Int?) == .some(nil))
	#expect(throws: DecodingError.self) {
		_ = try SBJRuntimeConstruction.constructValue(Int.self, fromJSON: Data("null".utf8))
	}
}

@Test func runtimeConstructionUsesExistingWritableMetadata() throws {
	var model = RuntimeConstructMutable()
	let property = try #require(RuntimeConstructMutable.sbjMutableProperties.first {
		$0.structuralMetadata.sourceName == "hitPoints"
	})
	let operand = try SBJRuntimeConstruction.constructValue(property.valueType, fromLiteral: "23")
	#expect(model.hitPoints == 10)
	#expect(property.setValue(operand, in: &model))
	#expect(model.hitPoints == 23)
	#expect(model.label == "Default")
}
