#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import Synchronization
import Testing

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
