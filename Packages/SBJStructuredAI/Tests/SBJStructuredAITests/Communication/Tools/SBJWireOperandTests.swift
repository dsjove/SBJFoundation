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
	@Test func precisionPreservingScalarsAndNoRecursiveOperands() throws {
		for value in [SBJSchemaValue.unsigned(UInt64.max), .signed(Int64.min),
					  .decimal(Decimal(string: "1234567890.123456789")!), .text("007"), .bool(true), .null] {
			#expect(try roundTrip(value) == value)
		}
		let dictionary: SBJSchemaValue = .dictionary([.init(key: .text("*"), value: .unsigned(UInt64.max)), .init(key: .text("0"), value: .unsigned(0))])
		#expect(throws: SBJAIError.unsupportedModelInput) { try roundTrip(dictionary) }
		#expect(throws: SBJAIError.unsupportedModelInput) { try roundTrip(.array([.signed(7), .null])) }
		#expect(throws: SBJAIError.unsupportedModelInput) { try roundTrip(.object(["name": .text("Unsupported native construction")])) }
		// Internal typed values continue to support bounded composites.
		#expect(dictionary.swiftOperand(as: [String: UInt64].self) as? [String: UInt64] == ["*": UInt64.max, "0": 0])
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func incompatibleValuesFailClosed() throws {
		let duplicates: SBJSchemaValue = .dictionary([.init(key: .text("a"), value: .signed(1)), .init(key: .text("a"), value: .signed(2))])
		#expect(duplicates.swiftOperand(as: [String: Int].self) == nil)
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
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeRegistrationContainsNoDepthUnrolledOperandFamily() throws {
		for tool in [SBJPathTool.write, .transform, .invoke] {
			let schema = try SBJNativePathSchema.parameters(for: tool)
			let json = String(decoding: try JSONEncoder().encode(schema), as: UTF8.self)
			#expect(json.contains("ScalarOperand"))
			#expect(!json.contains("Value_0") && !json.contains("Value_12"))
			#expect(!json.contains("Field_0") && !json.contains("Entry_0"))
		}
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func explicitDefaultInsertionAndNullAreDistinct() throws {
		let path = SBJEncodingNode.array([.object(["key": .string("Ingredients")])])
		let destination = SBJEncodingNode.object(["kind": .string("last")])
		let target = SBJResolvedKeyPath(keys: ["Ingredients"])
		let base: [String: SBJEncodingNode] = ["operation": .string("insert"), "path": path, "destination": destination]
		func arguments(_ fields: [String: SBJEncodingNode]) -> GeneratedContent {
			SBJEncodingNode.object(["operations": .array([.object(fields)])]).nativeContent
		}
		#expect(try SBJNativePathArguments.request(.transform, arguments(base)) ==
				.transform([.insert(collection: target, destination: .last, value: nil)]))
		var explicit = base
		explicit["value"] = SBJSchemaValue.null.toolValueNode
		#expect(try SBJNativePathArguments.request(.transform, arguments(explicit)) ==
				.transform([.insert(collection: target, destination: .last, value: .some(.null))]))
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func invocationDecodesOnlyExplicitTypedArguments() throws {
		let path = SBJResolvedKeyPath(keys: ["Device"])
		let content = SBJEncodingNode.object(["path": .array([.object(["key": .string("Device")])]),
			"method": .string("Connect() -> ()"), "arguments": .array([])]).nativeContent
		#expect(try SBJNativePathArguments.request(.invoke, content) ==
			.invoke(path: path, method: "Connect() -> ()", arguments: []))
		let malformed = SBJEncodingNode.object(["path": .array([]), "method": .string("Connect() -> ()")]).nativeContent
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJNativePathArguments.request(.invoke, malformed) }
	}
	#if DEBUG
	@Test func internalDeclaredWritableSamplePreservesConstraints() throws {
		let value = SBJSchemaValue.object(["caloriesPerServing": .signed(500)])
		let nutrition = try #require(value.swiftOperand(as: SBJStructureSampleNutrition.self) as? SBJStructureSampleNutrition)
		#expect(nutrition.caloriesPerServing == 500)
		#expect(nutrition.proteinGrams == SBJStructureSampleNutrition().proteinGrams)
		#expect(SBJSchemaValue.object(["caloriesPerServing": .signed(3000)]).swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
		#expect(SBJSchemaValue.object(["unknown": .signed(1)]).swiftOperand(as: SBJStructureSampleNutrition.self) == nil)
	}
	#endif
}
#endif
