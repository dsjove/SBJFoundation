import Foundation
import SBJStructuredAI

/// Controlled external inference substitute; actual assistant lifecycle is under test.
@MainActor
final class ControlledProvider: SBJAIProvider {
    var availability: SBJAIAvailability = .ready
    var structuralToolsEnabled = false
    var supportsStructuralTools: Bool { structuralToolsEnabled }
    var responseScript: (@MainActor (Int, Int, SBJAIModelInput) throws -> SBJAIModelOutput)?
    var measuredRegistrationTokens: Int?
    var measuredTextTokens: Int?
    private(set) var registrationMeasurements = 0
    func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration) async throws -> Int? {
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
    func tokenCount(for content: String) async throws -> Int? { measuredTextTokens }
    func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
        let session = ControlledSession(instructions: configuration.instructions)
        configureScript(session)
        configurations.append(configuration)
        sessions.append(session)
        return session
    }
    private func configureScript(_ session: ControlledSession) {
        let index = sessions.count
        if let responseScript { session.responseScript = { exchange, input in try responseScript(index, exchange, input) } }
    }
    private(set) var configurations: [SBJAIProviderSessionConfiguration] = []
    func makeSession(instructions: String) async throws -> any SBJAIProviderSession {
        let session = ControlledSession(instructions: instructions)
        configureScript(session)
        sessions.append(session)
        return session
    }
}

@MainActor
final class ControlledSession: SBJAIProviderSession {
    let instructions: String
    private(set) var prewarms = 0
    private(set) var exchanges = 0
    private(set) var inputs: [SBJAIModelInput] = []
    var provisionalSnapshot: String?
    var suspendResponse = false
    var failResponse = false
    var responseScript: (@MainActor (Int, SBJAIModelInput) throws -> SBJAIModelOutput)?
    private var responseWaiter: CheckedContinuation<Void, Never>?
    var isResponding: Bool { responseWaiter != nil }

    init(instructions: String) { self.instructions = instructions }
    func prewarm() async throws { prewarms += 1 }
    func respond(to input: SBJAIModelInput) async throws -> SBJAIModelOutput {
        inputs.append(input)
        exchanges += 1
        if suspendResponse { await withCheckedContinuation { responseWaiter = $0 } }
        if failResponse { throw ControlledProvider.Failure.response }
        if let responseScript { return try responseScript(exchanges, input) }
        return .text("Response \(exchanges)")
    }
    func respond(to input: SBJAIModelInput, observe: @MainActor (SBJAIProviderObservation) -> Void) async throws -> SBJAIModelOutput {
        if let provisionalSnapshot { observe(.provisionalText(provisionalSnapshot)) }
        observe(.submittedPayload("Controlled adapter: \(String(reflecting: input.messages))"))
        let output = try await respond(to: input)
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

