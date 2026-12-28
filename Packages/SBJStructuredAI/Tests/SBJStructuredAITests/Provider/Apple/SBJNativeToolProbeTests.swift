#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import Synchronization
import Testing
import SBJStructuredSemantics
@testable import SBJStructuredAI

private enum NativeProbeFailure: Error {
	case excessiveToolCalls
}

/// Callback accounting is independent of native transcript rollback. The
/// synthetic probes deliberately abort rather than exhaust the context window.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private final class ProbeInvocations: Sendable {
	private let arguments = Mutex<[[String]]>([])
	private let limit = 5

	var recorded: [[String]] {
		arguments.withLock { $0 }
	}

	func record(_ keys: [String], tool: String) throws {
		let count = arguments.withLock {
			$0.append(keys)
			return $0.count
		}
		print("Native \(tool) call \(count): \(keys)")
		guard count <= limit else { throw NativeProbeFailure.excessiveToolCalls }
	}
}

// Preserve the original minimal reproducer's model-facing contract. This tool
// is synthetic: it always returns the same path, irrespective of arguments.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private struct ResolveProbe: Tool {
	let name = "resolve"
	let description = "Find candidate key paths."
	let invocations = ProbeInvocations()

	@Generable
	struct Arguments {
		@Guide(description: "Approximate keys in ownership order")
		let keys: [String]
	}

	@concurrent
	func call(arguments: Arguments) async throws -> String {
		try invocations.record(arguments.keys, tool: name)
		let result = "Resolved key path: Life, Health, Hit Points."
		print("Native \(name) returning: \(result)")
		return result
	}
}

// Ordinary fact lookup control, following Apple's action-oriented naming and
// typed-argument pattern. Uses no application schemas or semantic services.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private struct WarehouseCodeProbe: Tool {
	let name = "lookupWarehouseCode"
	let description = "Find the warehouse code for an item."
	let invocations = ProbeInvocations()

	@Generable
	struct Arguments {
		@Guide(description: "Item name")
		let item: String
	}

	@concurrent
	func call(arguments: Arguments) async throws -> String {
		try invocations.record([arguments.item], tool: name)
		let result = arguments.item.caseInsensitiveCompare("red lantern") == .orderedSame
			? "QZ-731" : "Item not found"
		print("Native \(name) returning: \(result)")
		return result
	}
}

// The two probes change name, schema, result and prompt simultaneously; a
// difference in completion is diagnostic, not causal evidence. Preserve
// the original reproducer and vary one dimension at a time: verb-object
// name, String vs bounded key array, grounded vs constant output, instructions,
// and allowed vs a bounded profile transition. Use repeated fresh sessions on
// the same OS/model. Evaluate tool choice, argument grounding, output actually
// in transcript, call ordering/count and completed answer independently.
// Apple's Evaluations ToolCallEvaluator/TrajectoryExpectation can score
// native trajectories including calls with no expected tool; keep semantic
// actor correctness and real host effects in deterministic tests instead.
// https://developer.apple.com/documentation/evaluations/evaluating-tool-calling-behavior
/// Native diagnostic evaluations, not deterministic semantic tests. Both use
/// fresh system-model sessions without SBJStructuredAI's adapter or bridge.
@Suite("Native Apple tool completion", .serialized,
	.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_NATIVE_TOOL_PROBE")))
@MainActor
struct SBJNativeToolProbeTests {
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test(.timeLimit(.minutes(2)))
	func nativeToolProbe() async throws {
		let tool = ResolveProbe()
		let session = LanguageModelSession(
			model: SystemLanguageModel.default,
			tools: [tool],
			instructions: "Resolve requested key paths using the resolve tool."
		)
		defer { reportTrajectory(session, invocations: tool.invocations) }

		let response = try await session.respond(to: "Resolve Hit Points")
		print("Native response completed: \(response.content)")

		#expect(tool.invocations.recorded == [["Hit Points"]])
		for key in ["Life", "Health", "Hit Points"] {
			#expect(response.content.localizedCaseInsensitiveContains(key))
		}
	}

	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test(.timeLimit(.minutes(2)))
	func nativeWarehouseLookup() async throws {
		let tool = WarehouseCodeProbe()
		let session = LanguageModelSession(
			model: SystemLanguageModel.default,
			tools: [tool]
		)
		defer { reportTrajectory(session, invocations: tool.invocations) }

		let response = try await session.respond(to: "What is the warehouse code for the red lantern?")
		print("Native response completed: \(response.content)")

		#expect(tool.invocations.recorded.map { $0.map { $0.lowercased() } } == [["red lantern"]])
		#expect(response.content.contains("QZ-731"))
	}

	/// The native profile drives the actual package-adapter callback and
	/// returns deterministic synthetic evidence; unlike the two direct probes,
	/// this exercises session properties and the native lifecycle hooks.
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test(.timeLimit(.minutes(2)))
	func nativeProfileRoutesTypedEvidence() async throws {
		let candidate = try SBJResolutionCandidate(path: [.key("Life"), .key("Health"), .key("Hit Points")],
			weight: 1, unmatchedKeys: [], resolved: true, complete: true)
		let result = SBJPathResponse.resolve(.init(candidates: [candidate], unrecognizedKeys: [], searchComplete: true))
		let provider = SBJAppleAIProvider(model: SystemLanguageModel.default, fallback: { .unavailable })
		let session = try await provider.makeSession(configuration: .init(
			instructions: "Use resolve to find requested key paths. Report the actual resolved path.",
			tools: [SBJPathTool.resolve.definition], streamsResponses: false, maximumResponseTokens: 256
		))
		var calls: [SBJPathRequest] = []
		var events: [String] = []
		let output = try await session.respond(to: .init(messages: [.user("Resolve Hit Points")]), observe: { observation in
			if case .diagnostic(_, let message, _) = observation { events.append(message) }
		}, executeTool: { call in
			calls.append(call.request)
			guard calls.count <= 5 else { throw NativeProbeFailure.excessiveToolCalls }
			return result
		})
		guard case .text(let text) = output else { Issue.record("Missing completed answer"); return }
		#expect(calls.contains(.resolve(keys: ["Hit Points"])))
		#expect(text.localizedCaseInsensitiveContains("Hit Points"))
		#expect(events.contains { $0.hasPrefix("Native tool call: resolve;") })
		#expect(events.contains { $0.hasPrefix("Native tool output: resolve;") })
		#expect(events.contains { $0 == "Native profile produced a response." })
	}

	/// Inspect only call, output and final-response stages; do not print model
	/// reasoning. An error may roll back the session transcript, while our
	/// callback recorder still retains observed invocations.
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	private func reportTrajectory(_ session: LanguageModelSession, invocations: ProbeInvocations) {
		print("Observed native callback arguments: \(invocations.recorded)")
		for entry in session.transcript {
			switch entry {
			case .toolCalls, .toolOutput, .response:
				print("Native transcript: \(entry)")
			default:
				break
			}
		}
	}
}
#endif
