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
	private func writeValue(_ value: SBJEncodingNode) throws -> SBJSchemaValue {
		let content = SBJEncodingNode.object(["path": .array([]), "value": value]).nativeContent
		let request = try SBJNativePathArguments.request(.write, content)
		guard case .write(_, let result) = request else { throw SBJAIError.unexpectedModelOutput }
		return result
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeValuesPreservePrimitivesWithoutTypeDiscriminators() throws {
		#expect(try writeValue(.boolean(true)) == .bool(true))
		#expect(try writeValue(.number("100")) == .number(100))
		#expect(try writeValue(.string("007")) == .text("007"))
		#expect(try writeValue(.string("null")) == .text("null"))
		#expect(try writeValue(.null) == .null)
		let missing = SBJEncodingNode.object(["path": .array([])]).nativeContent
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJNativePathArguments.request(.write, missing) }
		let dictionary: SBJSchemaValue = .dictionary([.init(key: .text("*"), value: .unsigned(UInt64.max)), .init(key: .text("0"), value: .unsigned(0))])
		for composite in [dictionary, .array([.signed(7), .null]), .object(["name": .text("Unsupported native construction")])] {
			#expect(throws: SBJAIError.unsupportedModelInput) { try writeValue(composite.toolValueNode) }
		}
		#expect(throws: SBJAIError.unsupportedModelInput) { try writeValue(.array([.null])) }
		#expect(dictionary.swiftOperand(as: [String: UInt64].self) as? [String: UInt64] == ["*": UInt64.max, "0": 0])
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@MainActor
	@Test func rejectedNativeArgumentsAreObservedWithoutDispatch() async throws {
		var dispatched = false
		var observations: [SBJAIProviderObservation] = []
		let turn = SBJNativeTurnContext(execute: { _ in
			dispatched = true
			throw SBJAIError.unexpectedModelOutput
		}, observe: { observations.append($0) })
		let tool = try SBJNativePathTool(operation: .write)
		let malformed = SBJEncodingNode.object(["path": .array([])]).nativeContent
		let output = try await tool.dispatch(arguments: malformed, turn: turn)
		#expect(!dispatched)
		#expect(observations.count == 1)
		let event = try #require(observations.first)
		guard case .rejectedToolCall(_, let name, let bytes, let reason, let evidence) = event else {
			Issue.record("Expected native argument rejection"); return
		}
		#expect(name == "write")
		#expect(bytes == malformed.jsonString.utf8.count)
		#expect(reason == "Invalid native arguments")
		#expect(evidence.contains("invalidArguments"))
		#expect(output.jsonString.contains("invalidArguments"))
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func exactLiteralsUseDestinationTypeWithoutRounding() throws {
		let maximum = try writeValue(.string(String(UInt64.max)))
		#expect(maximum.swiftOperand(as: UInt64.self) as? UInt64 == UInt64.max)
		let minimum = try writeValue(.string(String(Int64.min)))
		#expect(minimum.swiftOperand(as: Int64.self) as? Int64 == Int64.min)
		let decimal = "1234567890.123456789"
		let exact = try writeValue(.string(decimal))
		#expect(exact.swiftOperand(as: Decimal.self) as? Decimal == Decimal(string: decimal, locale: Locale(identifier: "en_US_POSIX")))
		#expect(exact.swiftOperand(as: String.self) as? String == decimal)
		#expect(try writeValue(.string("256")).swiftOperand(as: UInt8.self) == nil)
		#expect(try writeValue(.number("1.5")).swiftOperand(as: Int.self) == nil)
		#expect(try writeValue(.boolean(true)).swiftOperand(as: Int.self) == nil)
		#expect(try writeValue(.string("nan")).swiftOperand(as: Double.self) == nil)
		let duplicates: SBJSchemaValue = .dictionary([.init(key: .text("a"), value: .signed(1)), .init(key: .text("a"), value: .signed(2))])
		#expect(duplicates.swiftOperand(as: [String: Int].self) == nil)
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func measurementRemainsTypedReadEvidenceNotAWriteGrammar() throws {
		let value: SBJSchemaValue = .measurement(amount: Decimal(string: "12.345")!, unit: "kg")
		#expect(value.toolValueNode == .object(["kind": .string("measurement"), "value": .object(["amount": .string("12.345"), "unit": .string("kg")])]))
		#expect(throws: SBJAIError.unsupportedModelInput) { try writeValue(value.toolValueNode) }
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeBatchPreservesOperationOrderAndRejectsExtraFields() throws {
		let path = SBJEncodingNode.array([.string("Servings")])
		let value = SBJSchemaValue.text("6")
		let write: [String: SBJEncodingNode] = ["operation": .string("write"), "path": path, "value": .string("6")]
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
	@Test func transformMemberSelectorsReusePathPrimitives() throws {
		let target = SBJResolvedKeyPath(keys: ["Items"])
		let path = SBJEncodingNode.array([.string("Items")])
		let pairs: [(SBJEncodingNode, SBJSemanticMemberReference)] = [(.string("3"), .key("3")), (.number("3"), .ordinal(3))]
		for (selector, member) in pairs {
			let remove: SBJEncodingNode = .object(["operation": .string("remove"), "path": path, "member": selector])
			let move: SBJEncodingNode = .object(["operation": .string("move"), "path": path, "member": selector,
				"destination": .object(["kind": .string("first")])])
			let arguments = SBJEncodingNode.object(["operations": .array([remove, move])]).nativeContent
			#expect(try SBJNativePathArguments.request(.transform, arguments) ==
					.transform([.removeMember(collection: target, member: member), .move(collection: target, member: member, destination: .first)]))
		}
	}
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeRegistrationContainsNoDepthUnrolledOperandFamily() throws {
		for tool in [SBJPathTool.write, .transform, .invoke] {
			let schema = try SBJNativePathSchema.parameters(for: tool)
			let json = String(decoding: try JSONEncoder().encode(schema), as: UTF8.self)
			#expect(json.contains("ScalarValue"))
			#expect(!json.contains("ScalarOperand") && !json.contains("Operand_") && !json.contains("MeasurementOperand"))
			#expect(!json.contains("Value_0") && !json.contains("Value_12"))
			#expect(!json.contains("Field_0") && !json.contains("Entry_0"))
		}
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func explicitDefaultInsertionAndNullAreDistinct() throws {
		let path = SBJEncodingNode.array([.string("Ingredients")])
		let destination = SBJEncodingNode.object(["kind": .string("last")])
		let target = SBJResolvedKeyPath(keys: ["Ingredients"])
		let base: [String: SBJEncodingNode] = ["operation": .string("insert"), "path": path, "destination": destination]
		func arguments(_ fields: [String: SBJEncodingNode]) -> GeneratedContent {
			SBJEncodingNode.object(["operations": .array([.object(fields)])]).nativeContent
		}
		#expect(try SBJNativePathArguments.request(.transform, arguments(base)) ==
				.transform([.insert(collection: target, destination: .last, value: nil)]))
		var explicit = base
		explicit["value"] = .null
		#expect(try SBJNativePathArguments.request(.transform, arguments(explicit)) ==
				.transform([.insert(collection: target, destination: .last, value: .some(.null))]))
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func invocationDecodesOnlyExplicitTypedArguments() throws {
		let path = SBJResolvedKeyPath(keys: ["Device"])
		let content = SBJEncodingNode.object(["path": .array([.string("Device")]),
			"method": .string("Connect() -> ()"), "arguments": .array([])]).nativeContent
		#expect(try SBJNativePathArguments.request(.invoke, content) ==
			.invoke(path: path, method: "Connect() -> ()", arguments: []))
		let scalar = SBJEncodingNode.object(["path": .array([.string("Device")]),
			"method": .string("Set value"), "arguments": .array([.string("42"), .boolean(false), .null])]).nativeContent
		#expect(try SBJNativePathArguments.request(.invoke, scalar) ==
			.invoke(path: path, method: "Set value", arguments: [.text("42"), .bool(false), .null]))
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
