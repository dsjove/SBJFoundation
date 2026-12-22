#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import Testing
import FoundationModels
@testable import SBJStructuredAI

@Suite @MainActor
struct SBJNativeLifecycleTests {
	@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
	@Test func restoredConversationUsesNativeRoles() throws {
		let (parts, history) = try SBJAppleAIProviderSession.render([
			.context("Restoration notice"),
			.historicalTurn(user: "First question", assistant: "First answer"),
			.user("Follow-up")
		])
		#expect(history.count == 2)
		guard case .prompt(let prompt) = history.first,
			  case .response(let response) = history.last else {
			Issue.record("Expected native prompt and response entries")
			return
		}
		guard case .text(let question) = prompt.segments.first,
			  case .text(let answer) = response.segments.first else {
			Issue.record("Expected text segments")
			return
		}
		#expect(question.content == "First question")
		#expect(answer.content == "First answer")
		#expect(parts.joined().contains("Restoration notice"))
		#expect(parts.last == "Follow-up")
		#expect(!parts.joined().contains("First question"))
		#expect(!parts.joined().contains("First answer"))
	}
	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_LIFECYCLE")))
	func systemModel() async throws {
		let assistant = SBJAssistant(host: SBJAIHost<Void>())
		try #require(assistant.availability == .ready)
		try await assistant.prepare()
		let measuredCapacity = try await assistant.contextCapacity()
		let capacity = try #require(measuredCapacity)
		#expect(capacity > 0)
		let measuredCount = try await assistant.tokenCount(for: "Hello")
		let count = try #require(measuredCount)
		#expect(count > 0)
		try await assistant.send("Say hello.")
		try await assistant.send("Say goodbye.")
		#expect(assistant.messages.count == 4)
		#expect(assistant.messages.last?.text.isEmpty == false)
		try assistant.reset()
		try await assistant.send("Say hello again.")
		#expect(assistant.messages.count == 2)
	}
	@Test(.enabled(if: SBJAITestEnvironment.current.isEnabled("SBJ_RUN_LIVE_PCC_LIFECYCLE")))
	func privateCloudCompute() async throws {
		let assistant = SBJAssistant(host: SBJAIHost<Void>(), configuration: .init(model: .privateCloudCompute))
		try #require(assistant.availability == .ready)
		try await assistant.prepare()
		let capacity = try await assistant.contextCapacity()
		if let capacity { #expect(capacity > 0) }
		try await assistant.send("Say hello.")
		#expect(assistant.messages.last?.role == .assistant)
		#expect(assistant.messages.last?.text.isEmpty == false)
	}
}
#endif
