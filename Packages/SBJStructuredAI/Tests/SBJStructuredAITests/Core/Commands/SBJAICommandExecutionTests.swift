import Foundation
import Testing
@testable import SBJStructuredAI

@MainActor
private final class SimulatedCommandDevice {
    var authorized = true
    var valid = true
    var current = true
    var dispatches: [SBJAICommandRequest] = []
    var completions: [SBJAICommandHandler.Completion] = []
    enum Failure: Error { case invalid }

    func executor(timeout: Duration) -> SBJAICommandExecution {
        .init(handler: .init(resolve: { _ in .init(name: "Start timer", target: "timer-01") },
            validate: { [self] _ in if !valid { throw Failure.invalid } },
            authorize: { [self] _ in authorized },
            dispatch: { [self] request, completion in
                dispatches.append(request)
                completions.append(completion)
            }), timeout: timeout)
    }

    func selection(id: UUID) -> SBJAICommandSelection {
        .init(id: id, documentID: "kitchen", revision: 1, declarationPath: ["@method:startTimer"],
            resolvedPath: ["@method:startTimer"], receiverIdentityPath: [], receiverIsPositional: false, parameterNames: ["Seconds"],
            arguments: Data("[30]".utf8))
    }
}

@Suite("External command execution")
@MainActor
struct SBJAICommandExecutionTests {
    @Test func exactReviewDispatchesOnlyOnceAndAcknowledgmentIsAuthoritative() throws {
        let device = SimulatedCommandDevice()
        let execution = device.executor(timeout: .seconds(5))
        let selection = device.selection(id: UUID())
        try execution.propose(selection, isCurrent: { device.current })
        let review = try #require(execution.pendingReview)
        #expect(review.destination.target == "timer-01")
        #expect(device.dispatches.isEmpty)
        #expect(throws: SBJAICommandExecution.Failure.noMatchingProposal) { try execution.approve(id: UUID()) }
        try execution.approve(id: selection.id)
        #expect(device.dispatches == [review])
        #expect(execution.state == .awaitingAcknowledgment(review))
        #expect(throws: SBJAICommandExecution.Failure.noMatchingProposal) { try execution.approve(id: selection.id) }
        device.completions[0](.executed("Timer started"))
        #expect(execution.state == .completed(review, .executed("Timer started")))
        device.completions[0](.notExecuted("Duplicate callback"))
        #expect(execution.state == .completed(review, .executed("Timer started")))
        #expect(throws: SBJAICommandExecution.Failure.duplicate) {
            try execution.propose(selection, isCurrent: { true })
        }
        #expect(device.dispatches.count == 1)
    }

    @Test func rejectionAndStaleReviewNeverDispatch() throws {
        let device = SimulatedCommandDevice()
        let execution = device.executor(timeout: .seconds(5))
        let first = device.selection(id: UUID())
        try execution.propose(first, isCurrent: { device.current })
        let review = try #require(execution.pendingReview)
        try execution.reject(id: first.id)
        #expect(execution.state == .rejected(review))
        #expect(throws: SBJAICommandExecution.Failure.duplicate) { try execution.propose(first, isCurrent: { true }) }
        let second = device.selection(id: UUID())
        try execution.propose(second, isCurrent: { device.current })
        device.current = false
        #expect(throws: SBJAICommandExecution.Failure.stale) { try execution.approve(id: second.id) }
        #expect(device.dispatches.isEmpty)
        #expect(execution.pendingReview == nil)
    }

    @Test func authorizationAndValidationAreRecheckedAtDispatch() throws {
        let device = SimulatedCommandDevice()
        let execution = device.executor(timeout: .seconds(5))
        device.authorized = false
        #expect(throws: SBJAICommandExecution.Failure.unauthorized) {
            try execution.propose(device.selection(id: UUID()), isCurrent: { true })
        }
        device.authorized = true
        let first = device.selection(id: UUID())
        try execution.propose(first, isCurrent: { true })
        device.authorized = false
        #expect(throws: SBJAICommandExecution.Failure.unauthorized) { try execution.approve(id: first.id) }
        device.authorized = true
        let second = device.selection(id: UUID())
        try execution.propose(second, isCurrent: { true })
        device.valid = false
        #expect(throws: SimulatedCommandDevice.Failure.invalid) { try execution.approve(id: second.id) }
        #expect(device.dispatches.isEmpty)
    }

    @Test func stopWaitingRequiresAuthoritativeReconciliation() throws {
        let device = SimulatedCommandDevice()
        let execution = device.executor(timeout: .seconds(5))
        let first = device.selection(id: UUID())
        try execution.propose(first, isCurrent: { true })
        let review = try #require(execution.pendingReview)
        try execution.approve(id: first.id)
        execution.stopWaiting(id: first.id)
        guard case .uncertain(let pending, _) = execution.state else { Issue.record("Expected unknown outcome"); return }
        #expect(pending == review)
        #expect(throws: SBJAICommandExecution.Failure.busy) {
            try execution.propose(device.selection(id: UUID()), isCurrent: { true })
        }
        execution.reconcile(id: UUID(), acknowledgment: .executed("Unrelated"))
        if case .uncertain = execution.state {} else { Issue.record("Unrelated reconciliation changed outcome") }
        execution.reconcile(id: first.id, acknowledgment: .notExecuted("Confirmed at equipment"))
        #expect(execution.state == .completed(review, .notExecuted("Confirmed at equipment")))
        #expect(device.dispatches.count == 1)
    }

    @Test func timeoutDoesNotRetryAndLateAcknowledgmentIsAccepted() async throws {
        let device = SimulatedCommandDevice()
        let execution = device.executor(timeout: .milliseconds(10))
        let selection = device.selection(id: UUID())
        try execution.propose(selection, isCurrent: { true })
        let review = try #require(execution.pendingReview)
        try execution.approve(id: selection.id)
        let deadline = ContinuousClock.now.advanced(by: .seconds(30))
        while execution.state == .awaitingAcknowledgment(review) && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        guard case .uncertain(let pending, let reason) = execution.state else {
            Issue.record("Expected acknowledgment timeout; actual state: \(execution.state)")
            return
        }
        #expect(pending == review)
        #expect(reason == "Acknowledgment timed out; execution is unknown.")
        #expect(device.dispatches.count == 1)
        device.completions[0](.indeterminate("Transport unavailable"))
        if case .uncertain = execution.state {} else { Issue.record("Indeterminate acknowledgment resolved the command") }
        device.completions[0](.executed("Late device acknowledgment"))
        #expect(execution.state == .completed(review, .executed("Late device acknowledgment")))
        #expect(device.dispatches.count == 1)
    }
}
