import Foundation
import SBJStructuredAI

/// Controlled external inference substitute; actual assistant lifecycle is under test.
@MainActor
final class ControlledProvider: SBJAIProvider {
	var availability: SBJAIAvailability = .ready
	var structuralToolsEnabled = false
	var supportsStructuralTools: Bool { structuralToolsEnabled }
	var responseScript: (@MainActor (Int, Int, SBJAIModelInput) throws -> SBJAIModelOutput)?
	var callbackScript: (@MainActor (SBJAIModelInput, SBJAIExecuteTool) async throws -> SBJAIModelOutput)?
	var diagnosticObservations: [SBJAIProviderObservation] = []
	var suspendAfterCallback = false
	var supportsHistoryReset = false
	var measuredRegistrationTokens: Int?
	var measuredTextTokens: Int?
	private(set) var registrationMeasurements = 0
	func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
						   observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int? {
		registrationMeasurements += 1
		return measuredRegistrationTokens
	}
	private(set) var preparations = 0
	private(set) var sessions: [ControlledSession] = []
	var failPreparation = false
	var suspendPreparation = false
	private var preparationWaiter: CheckedContinuation<Void, Never>?
	var isPreparing: Bool { preparationWaiter != nil }
	enum Failure: Error { case preparation, response }

	func prepare() async throws {
		preparations += 1
		if suspendPreparation { await withCheckedContinuation { preparationWaiter = $0 } }
		if failPreparation { throw Failure.preparation }
	}
	func resumePreparation() {
		let waiter = preparationWaiter
		preparationWaiter = nil
		waiter?.resume()
	}
	func contextCapacity() async throws -> Int? { 4096 }
	func tokenCount(for content: String) async throws -> Int? {
		return measuredTextTokens
	}
	func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
		let session = ControlledSession(instructions: configuration.instructions, streamsResponses: configuration.streamsResponses)
		configureScript(session)
		session.callbackScript = callbackScript
		session.diagnosticObservations = diagnosticObservations
		session.suspendAfterCallback = suspendAfterCallback
		session.supportsHistoryReset = supportsHistoryReset
		configurations.append(configuration)
		sessions.append(session)
		return session
	}
	private func configureScript(_ session: ControlledSession) {
		let index = sessions.count
		if let responseScript { session.responseScript = { exchange, input in try responseScript(index, exchange, input) } }
	}
	private(set) var configurations: [SBJAIProviderSessionConfiguration] = []

}

@MainActor
final class ControlledSession: SBJAIProviderSession {
	let instructions: String
	private let streamsResponses: Bool
	private(set) var prewarms = 0
	private(set) var synthesisRequests = 0
	private(set) var historyResets = 0
	var supportsHistoryReset = false
	func restrictToolsToSynthesis() { synthesisRequests += 1 }
	func resetHistoryAfterContextLimit() -> Bool {
		guard supportsHistoryReset else { return false }
		historyResets += 1
		return true
	}
	private(set) var exchanges = 0
	private(set) var inputs: [SBJAIModelInput] = []
	var provisionalSnapshot: String?
	var callbackScript: (@MainActor (SBJAIModelInput, SBJAIExecuteTool) async throws -> SBJAIModelOutput)?
	var diagnosticObservations: [SBJAIProviderObservation] = []
	var suspendAfterCallback = false
	var suspendResponse = false
	var failResponse = false
	var responseScript: (@MainActor (Int, SBJAIModelInput) throws -> SBJAIModelOutput)?
	private var responseWaiter: CheckedContinuation<Void, Never>?
	var isResponding: Bool { responseWaiter != nil }

	init(instructions: String, streamsResponses: Bool) {
		self.instructions = instructions
		self.streamsResponses = streamsResponses
	}
	func prewarm() async throws { prewarms += 1 }
	func respond(to input: SBJAIModelInput, observe: @escaping @MainActor (SBJAIProviderObservation) -> Void,
				 executeTool: @escaping SBJAIExecuteTool) async throws -> SBJAIModelOutput {
		inputs.append(input)
		exchanges += 1
		if streamsResponses, let provisionalSnapshot { observe(.provisionalText(provisionalSnapshot)) }
		observe(.submittedPayload("Controlled adapter: \(String(reflecting: input.messages))"))
		observe(.resourceMeasurement(name: "controlledBeforeResponse", value: 123))
		for observation in diagnosticObservations { observe(observation) }
		let output: SBJAIModelOutput
		if suspendResponse { await withCheckedContinuation { responseWaiter = $0 } }
		if failResponse { throw ControlledProvider.Failure.response }
		if let callbackScript {
			observe(.lifecycle("Controlled tool callback entered."))
			output = try await callbackScript(input, executeTool)
			observe(.lifecycle("Controlled tool callback returned."))
			if suspendAfterCallback { await withCheckedContinuation { responseWaiter = $0 } }
		}
		else if let responseScript { output = try responseScript(exchanges, input) }
		else { output = .text("Response \(exchanges)") }
		if case .text(let text) = output { observe(.receivedPayload(text)) }
		observe(.resourceMeasurement(name: "controlledTokenCount", value: nil))
		return output
	}
	func resumeResponse() {
		let waiter = responseWaiter
		responseWaiter = nil
		waiter?.resume()
	}
}

