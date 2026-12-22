#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels
import SBJStructuredSemantics
import SBJStructure
import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Native typed operand transport")
struct SBJNativeOperandTests {
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	private func roundTrip(_ value: SBJSchemaValue) throws -> SBJSchemaValue {
		let content = GeneratedContent(properties: ["path": GeneratedContent(kind: .array([])), "value": value.toolValueNode.nativeContent])
		let request = try SBJNativePathArguments.request(.write, content)
		guard case .write(_, let result) = request else { throw SBJAIError.unexpectedModelOutput }
		return result
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func exactNestedValuesAndLiteralKeys() throws {
		let dictionary: SBJSchemaValue = .dictionary([.init(key: .text("*"), value: .unsigned(UInt64.max)), .init(key: .text("0"), value: .unsigned(0))])
		#expect(try roundTrip(dictionary) == dictionary)
		#expect(try roundTrip(dictionary).swiftOperand(as: [String: UInt64].self) as? [String: UInt64] == ["*": UInt64.max, "0": 0])
		let array: SBJSchemaValue = .array([.signed(7), .null])
		#expect(try roundTrip(array) == array)
		#expect(try roundTrip(array).swiftOperand(as: [Int].self) == nil)
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func incompatibleValuesFailClosed() throws {
		let duplicates: SBJSchemaValue = .dictionary([.init(key: .text("a"), value: .signed(1)), .init(key: .text("a"), value: .signed(2))])
		#expect(try roundTrip(duplicates).swiftOperand(as: [String: Int].self) == nil)
		#expect(try roundTrip(.signed(256)).swiftOperand(as: UInt8.self) == nil)
		#expect(try roundTrip(.number(1.5)).swiftOperand(as: Int.self) == nil)
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func measurementEvidenceIsReusable() throws {
		let value: SBJSchemaValue = .measurement(amount: Decimal(string: "12.345")!, unit: "kg")
		#expect(try roundTrip(value) == value)
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeBatchPreservesOperationOrderAndRejectsExtraFields() throws {
		let path = SBJEncodingNode.array([.object(["key": .string("Servings")])])
		let value = SBJSchemaValue.signed(6)
		let write: [String: SBJEncodingNode] = ["operation": .string("write"), "path": path, "value": value.toolValueNode]
		let remove: SBJEncodingNode = .object(["operation": .string("remove"), "path": path])
		func arguments(_ fields: [String: SBJEncodingNode]) -> GeneratedContent {
			SBJEncodingNode.object(["operations": .array([.object(fields), remove])]).nativeContent
		}
		let target = SBJResolvedKeyPath(keys: ["Servings"])
		#expect(try SBJNativePathArguments.request(.transform, arguments(write)) == .transform([.write(path: target, value: value), .remove(path: target)]))
		var invalid = write
		invalid["extra"] = .boolean(true)
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJNativePathArguments.request(.transform, arguments(invalid)) }
	}
	#if DEBUG
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func declaredWritableSamplePreservesConstraints() throws {
		let value = try roundTrip(.object(["caloriesPerServing": .signed(500)]))
		let nutrition = try #require(value.swiftOperand(as: SBJStructureSampleNutrition.self) as? SBJStructureSampleNutrition)
		#expect(nutrition.caloriesPerServing == 500)
		#expect(nutrition.proteinGrams == SBJStructureSampleNutrition().proteinGrams)
		#expect(try roundTrip(.object(["caloriesPerServing": .signed(3000)])).swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
		#expect(try roundTrip(.object(["unknown": .signed(1)])).swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
	}
	#endif
}
#endif
