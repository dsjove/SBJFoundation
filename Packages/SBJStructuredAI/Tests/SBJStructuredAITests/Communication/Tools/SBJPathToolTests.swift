import Foundation
import SBJStructuredSemantics
import Testing
@testable import SBJStructuredAI

@Suite("Executable path tooling")
struct SBJPathToolTests {
	private let capabilities: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads, .mutations]

	@Test func canonicalToolsRespectCapabilities() {
		#expect(SBJPathTool.available(capabilities: capabilities) == [.resolve, .describe, .read, .write, .transform])
		#expect(SBJPathTool.available(capabilities: [.staticDiscovery]) == [.resolve, .describe])
		#expect(SBJPathTool.available(capabilities: [.staticDiscovery, .runtimeReads]) == [.resolve, .describe, .read])
		#expect(SBJPathTool.available(capabilities: []).isEmpty)
		#expect(SBJPathTool.available(capabilities: capabilities, prospective: true) == [.resolve, .describe, .read, .write])
		#expect(SBJPathTool.available(capabilities: capabilities.union(.commands)) == [.resolve, .describe, .read, .transform, .invoke])
		#expect(SBJPathTool.available(capabilities: capabilities.union(.commands), prospective: true) == [.resolve, .describe, .read, .write, .invoke])
	}

	@Test func typedRequestsPreserveLiteralAndOrdinalPaths() throws {
		let path = SBJResolvedKeyPath(components: [.key("Ingredients"), .ordinal(3), .key("3")])
		try SBJPathTool.read.validate(.read(path: path))
		#expect(throws: SBJAIError.unsupportedModelInput) {
			try SBJPathTool.read.validate(.read(path: .init(components: [.ordinal(0)])))
		}
	}

	@Test func directWriteAndAtomicTransformPreserveSemanticOperations() throws {
		let collection = SBJResolvedKeyPath(keys: ["Ingredients"])
		let move = SBJSemanticTransformation.move(collection: collection, member: .key("Salt"), destination: .first)
		let write = SBJSemanticTransformation.write(path: .init(keys: ["Servings"]), value: .signed(6))
		try SBJPathTool.write.validate(.write(path: .init(keys: ["Servings"]), value: .signed(6)))
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJPathTool.write.validate(.transform([write])) }
		try SBJPathTool.transform.validate(.transform([move, write]))
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJPathTool.transform.validate(.transform([])) }
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJPathTool.read.validate(.transform([write])) }
	}
}

#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels

@Suite("Native path registration and session context")
@MainActor
struct SBJNativePathToolTests {
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeToolsCoverCanonicalPolicy() throws {
		do {
			let definitions = SBJPathTool.available(capabilities: [.staticDiscovery, .runtimeReads, .mutations]).map(\.definition)
			let tools = try SBJNativeTools(definitions: definitions)
			#expect(tools.map { $0.name } == definitions.map(\.name))
			let commands = SBJPathTool.available(capabilities: [.staticDiscovery, .runtimeReads, .mutations, .commands]).map(\.definition)
			#expect(try SBJNativeTools(definitions: commands).map { $0.name } == commands.map(\.name))
		}
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativePathRegistrationUsesOnlyStringAndIntegerComponents() throws {
		for tool in [SBJPathTool.describe, .read, .write, .transform, .invoke] {
			let schema = try SBJNativePathSchema.parameters(for: tool)
			let data = try JSONEncoder().encode(schema)
			let json = try JSONSerialization.jsonObject(with: data)
			let raw = try #require(json as? [String: Any])
			let definitions = try #require(raw["$defs"] as? [String: Any])
			let component = try #require(definitions["PathComponent"] as? [String: Any])
			let options = try #require(component["anyOf"] as? [[String: Any]])
			#expect(options.count == 2)
			#expect(Set(options.compactMap { $0["type"] as? String }) == Set(["string", "integer"]))
			#expect(definitions["KeyComponent"] == nil && definitions["OrdinalComponent"] == nil)
		}
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeResolveGuidePreservesAllPossibleTargetKeys() throws {
		let schema = try SBJNativePathSchema.parameters(for: .resolve)
		let encoded = String(decoding: try JSONEncoder().encode(schema), as: UTF8.self)
		#expect(encoded.contains("Include all possible target keys from the request"))
		#expect(encoded.contains("including owner and property names"))
		#expect(encoded.contains("Keep specific names, even when uncertain"))
		#expect(!encoded.contains("Do not replace them with general terms"))
		#expect(encoded.contains("Use ownership order when known"))
		#expect(!encoded.contains("Exclude the value to set"))
		let keys = ["Olive oil", "Quantity", "3"]
		let request = try SBJNativePathArguments.request(.resolve, GeneratedContent(properties: ["keys": keys]))
		// The guide helps the model select keys; decoding preserves every
		// literal key, including numeric-looking names.
		#expect(request == .resolve(keys: keys))
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeDispatchProducesCanonicalRequest() async throws {
		let response = SBJPathResponse.failure(.init(path: nil, reason: .unavailable))
		var calls = 0
		let turn = SBJNativeTurnContext(execute: { call in
			calls += 1
			#expect(call.name == "resolve")
			#expect(call.request == .resolve(keys: ["Name"]))
			return response
		}, observe: { _ in })
		let tool = try SBJNativePathTool(operation: .resolve)
		let arguments = GeneratedContent(properties: ["keys": ["Name"]])
		let malformed = GeneratedContent(properties: ["wrong": ["Name"]])
		let rejected = try await tool.dispatch(arguments: malformed, turn: turn)
		#expect(rejected.jsonString.contains("invalidArguments"))
		#expect(calls == 0)
		let actual = try await tool.dispatch(arguments: arguments, turn: turn)
		#expect(actual.kind == response.encodingNode.nativeContent.kind)
		#expect(calls == 1)
		turn.finish()
		await #expect(throws: CancellationError.self) {
			_ = try await tool.dispatch(arguments: arguments, turn: turn)
		}
		#expect(calls == 1)
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeProfileOwnsIndependentSessionProperties() throws {
		let tools = try SBJNativeTools(definitions: [SBJPathTool.resolve.definition])
		let profile = SBJAppleSessionProfile(
			model: SystemLanguageModel.default,
			instructions: .init(instructions: "Use native tools when appropriate.", tools: tools),
			maximumResponseTokens: 128
		)
		let first = LanguageModelSession(profile: profile)
		let second = LanguageModelSession(profile: SBJAppleSessionProfile(
			model: SystemLanguageModel.default,
			instructions: .init(instructions: "Use native tools when appropriate.", tools: tools),
			maximumResponseTokens: 128
		))
		#expect(first.properties.sbjActiveTurn == nil)
		#expect(second.properties.sbjActiveTurn == nil)
		let context = SBJNativeTurnContext(execute: { _ in .failure(.init(path: nil, reason: .unavailable)) }, observe: { _ in })
		first.properties.sbjActiveTurn = context
		#expect(first.properties.sbjActiveTurn === context)
		#expect(second.properties.sbjActiveTurn == nil)
		context.finish()
		first.properties.sbjActiveTurn = nil
		#expect(first.properties.sbjActiveTurn == nil)
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeResultPathCanBeReusedWithoutConversion() throws {
		let path = SBJResolvedKeyPath(components: [.key("Items"), .ordinal(3), .key("3")])
		let result = SBJPathResponse.failure(.init(path: path, reason: .unavailable))
		guard case .structure(let fields, _) = result.encodingNode.nativeContent.kind else { throw SBJAIError.unexpectedModelOutput }
		let operand = try #require(fields["path"])
		let arguments = GeneratedContent(properties: ["path": operand])
		#expect(try SBJNativePathArguments.request(.read, arguments) == .read(path: path))
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func nativeDecisionAuditUsesOnlyObservedCurrentTurnEvidence() {
		var events: [String] = []
		var categories: [SBJAIProviderObservation.DiagnosticKind] = []
		let turn = SBJNativeTurnContext(execute: { _ in
			throw SBJAIError.unexpectedModelOutput
		}, observe: {
			if case .diagnostic(let kind, let message, _) = $0 {
				categories.append(kind)
				events.append(message)
			}
		})
		func prompt(_ id: String) -> Transcript.Entry {
			.prompt(.init(id: id, metadata: [:], segments: [.text(.init(content: "Inspect"))],
				options: GenerationOptions(), responseFormat: nil,
				contextOptions: ContextOptions(includeSchemaInPrompt: nil, reasoningLevel: nil)))
		}
		func reasoning(_ id: String) -> Transcript.Entry {
			.reasoning(.init(id: id, metadata: [:], segments: [.text(.init(content: "Synthetic diagnostic"))], signature: nil))
		}
		let history = [prompt("old-prompt"), reasoning("old-reason"), prompt("current-prompt"), reasoning("current-reason")]
		let observed = Transcript.ToolCall(id: "native-1", metadata: ["purpose": "synthetic"], toolName: "describe",
			arguments: GeneratedContent(properties: ["path": ["Items"]]))
		turn.observeToolDecision(observed, history: history)
		turn.observeReasoning(in: history)
		let empty = Transcript.ToolCall(id: "native-2", toolName: "read", arguments: GeneratedContent(properties: ["path": ["Items"]]))
		turn.observeToolDecision(empty, history: history)
		#expect(events.filter { $0.hasPrefix("Native reasoning entry: current-reason") }.count == 1)
		#expect(!events.contains { $0.contains("old-reason") })
		#expect(events.contains { $0.hasPrefix("Native tool metadata: describe; native call ID: native-1") && $0.contains("purpose") && $0.contains("synthetic") })
		#expect(events.contains { $0.hasPrefix("Native tool metadata: read; native call ID: native-2") && $0.contains("Not provided by model.") })
		#expect(categories == [.reasoning, .toolCall, .toolMetadata, .toolCall, .toolMetadata])
		let count = events.count
		turn.finish()
		turn.observeToolDecision(observed, history: history)
		#expect(events.count == count)
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func malformedNativeComponentsFailClosed() throws {
		let invalid: [SBJEncodingNode] = [
			.object(["key": .string("3"), "ordinal": .number("3")]),
			.object(["key": .string("3")]),
			.object(["alternatives": .array([.string("1"), .string("2")])]),
			.object(["branches": .object(["A": .array([.string("Name")])])]),
			.number("0"), .number("-1"), .number("1.5"), .boolean(true), .null, .array([])
		]
		for component in invalid {
			let arguments = SBJEncodingNode.object(["path": .array([component])]).nativeContent
			#expect(throws: SBJAIError.unsupportedModelInput) { try SBJNativePathArguments.request(.read, arguments) }
		}
		let exact = SBJEncodingNode.object(["path": .array([.string("Items"), .number("3"), .string("3")])]).nativeContent
		#expect(try SBJNativePathArguments.request(.describe, exact) ==
				.describe(path: .init(components: [.key("Items"), .ordinal(3), .key("3")])))
		let root = SBJEncodingNode.object(["path": .array([])]).nativeContent
		#expect(try SBJNativePathArguments.request(.read, root) == .read(path: .init(keys: [])))
	}
}
#endif
