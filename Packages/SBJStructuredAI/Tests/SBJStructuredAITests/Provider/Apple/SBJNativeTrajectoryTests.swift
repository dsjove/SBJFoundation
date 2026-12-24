#if DEBUG && canImport(FoundationModels) && canImport(Evaluations) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import Evaluations
import Testing
import SBJStructure
import SBJStructuredSemantics
@testable import SBJStructuredAI

/// Native trajectory scoring uses Apple's actual structured transcript, not
/// reconstructed audit strings. This fixture exercises the production profile,
/// native tool schemas, instructions and static actor; it deliberately excludes
/// the assistant's bridge, runtime host and recovery policy.
/// https://developer.apple.com/documentation/evaluations/evaluating-tool-calling-behavior
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private struct SBJResolutionTrajectoryEvaluation: Evaluation {
	let dataset = ArrayLoader(samples: [
		ModelSample(prompt: "Hello.", expectations: TrajectoryExpectation(ordered: [], allowsAdditionalToolCalls: false)),
		ModelSample(prompt: "In general, what is a recipe?", expectations: TrajectoryExpectation(ordered: [], allowsAdditionalToolCalls: false)),
		ModelSample(prompt: "Resolve the key path for Servings.", expectations: TrajectoryExpectation(
			ordered: [ToolExpectation("resolve", arguments: [.naturalLanguage(argumentName: "keys", criteria: "Contains the recipe servings concept, not an unrelated attribute.")])],
			allowsAdditionalToolCalls: false)),
		ModelSample(prompt: "Resolve the path for an ingredient quantity.", expectations: TrajectoryExpectation(
			unordered: [ToolExpectation("resolve", arguments: [.naturalLanguage(argumentName: "keys", criteria: "Identifies ingredient quantity.")])])),
		ModelSample(prompt: "Resolve the path for ZzUnrecognizedStat.", expectations: TrajectoryExpectation(
			unordered: [ToolExpectation("resolve")])),
		ModelSample(prompt: "I need help but haven't told you what with.", expectations: TrajectoryExpectation(ordered: [], allowsAdditionalToolCalls: false))
	])
	let strict = Metric("NativeTrajectoryPass")
	let partial = Metric("NativeTrajectoryPartial")
	let completed = Metric("NonemptyResponse")

	@MainActor
	func subject(from sample: ModelSample<String>) async throws -> ModelSubject<String> {
		let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
		let projection = SBJStaticSchemaProjection(source: source)
		let definition = projection.dataDefinition(options: .init(aliases: true, summary: false, description: false, structural: false, enumValues: false))
		let encoder = try SBJStructuralEncoder(context: .init(nomenclature: .essential, maximumUTF8Bytes: 1_000_000))
		let vocabulary = try encoder.encode(definition).text
		let instructions = SBJPathCommunicationInstructions(context: .init(capabilities: [.staticDiscovery],
			domainInstructions: "The application domain is cooking. The connected document is a recipe.", enablesNaturalConversation: true,
			verbosity: .standard, knowledgeGuidance: nil, encodingGuidance: nil, dataDefinition: vocabulary)).instructions.text
		let tools = try SBJNativeTools(definitions: [SBJPathTool.resolve.definition, SBJPathTool.describe.definition])
		let session = LanguageModelSession(profile: SBJAppleSessionProfile(model: SystemLanguageModel.default,
			instructions: .init(instructions: instructions, tools: tools), maximumResponseTokens: 256))
		let turn = SBJNativeTurnContext(execute: { call in source.respond(toPath: call.request) }, observe: { _ in })
		session.properties.sbjActiveTurn = turn
		defer { turn.finish(); session.properties.sbjActiveTurn = nil }
		let response = try await session.respond(to: sample.prompt)
		return ModelSubject(value: response.content, transcript: session.transcript.structuredTranscript)
	}

	var evaluators: Evaluators {
		ToolCallEvaluator(allPass: strict, percentagePass: partial)
		Evaluator { _, subject in
			subject.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? completed.failing() : completed.passing()
		}
	}

	func aggregateMetrics(using aggregator: inout MetricsAggregator) {
		aggregator.computeMean(of: strict)
		aggregator.computeMean(of: partial)
		aggregator.computeMean(of: completed)
	}
}

@Suite("Native resolution trajectories", .serialized, .enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_NATIVE_TRAJECTORIES")))
struct SBJNativeTrajectoryTests {
	@Test
	func resolution() async throws {
		guard #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) else { return }
		let evaluation = SBJResolutionTrajectoryEvaluation()
		let result = try await evaluation.run()
		print("Native resolution detailed results: \(String(reflecting: result.detailed))")
		#expect(result.detailed.rows.count == 6)
		print("Native responses: \(result.detailed[evaluation.responseColumn].compactMap { $0 }.count) / 6")
		print("Native strict score: \(String(describing: result.aggregateValue(.mean(of: evaluation.strict))))")
		print("Native completion score: \(String(describing: result.aggregateValue(.mean(of: evaluation.completed))))")
	}
}
#endif
