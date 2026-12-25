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
	@Test func malformedNativeComponentsFailClosed() {
		let ambiguous = GeneratedContent(properties: ["key": "3", "ordinal": 3])
		let arguments = GeneratedContent(properties: ["path": [ambiguous]])
		#expect(throws: SBJAIError.unsupportedModelInput) { try SBJNativePathArguments.request(.read, arguments) }
	}
}
#endif
