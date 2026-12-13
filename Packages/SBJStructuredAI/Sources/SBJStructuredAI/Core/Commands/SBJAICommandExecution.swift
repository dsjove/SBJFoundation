import Foundation
import Observation

/// A validated structural selection, not a device address. The host maps the
/// resolved document path and method overload to a concrete command destination.
public struct SBJAICommandSelection: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let documentID: String
    public let revision: Int
    public let declarationPath: [String]
    public let resolvedPath: [String]
    public let receiverIdentityPath: [String]
    public let receiverIsPositional: Bool
    /// Parameter titles in declaration order for review of the exact argument array.
    public let parameterNames: [String]
    /// Ordered JSON argument array, checked against the method's Swift signature.
    public let arguments: Data

    init(id: UUID, documentID: String, revision: Int, declarationPath: [String],
         resolvedPath: [String], receiverIdentityPath: [String], receiverIsPositional: Bool, parameterNames: [String], arguments: Data) {
        self.id = id
        self.documentID = documentID
        self.revision = revision
        self.declarationPath = declarationPath
        self.resolvedPath = resolvedPath
        self.receiverIdentityPath = receiverIdentityPath
        self.receiverIsPositional = receiverIsPositional
        self.parameterNames = parameterNames
        self.arguments = arguments
    }
}

/// The host's canonical command and stable equipment identifier. Never use a
/// mutable array position or a guessed display name as a physical destination.
public struct SBJAICommandDestination: Sendable, Equatable {
    public let name: String
    public let target: String

    public init(name: String, target: String) {
        self.name = name
        self.target = target
    }
}

/// Immutable, resolved request that is presented for approval and then dispatched.
public struct SBJAICommandRequest: Sendable, Equatable, Identifiable {
    public let selection: SBJAICommandSelection
    public let destination: SBJAICommandDestination
    public var id: UUID { selection.id }
}

/// Only the equipment adapter may report an acknowledgment. A transport failure is
/// indeterminate unless the adapter can establish that the operation did not execute.
public enum SBJAICommandAcknowledgment: Sendable, Equatable {
    case executed(String)
    case notExecuted(String)
    case indeterminate(String)
}

/// Host-owned resolution, validation, authorization, and dispatch. Resolution, validation and authorization
/// must be side-effect-free. Dispatch must return promptly and use the request ID as
/// its idempotency key. Enforce permissions and interlocks at the actual device boundary.
@MainActor
public struct SBJAICommandHandler {
    public typealias Completion = @MainActor @Sendable (SBJAICommandAcknowledgment) -> Void
    public let resolve: @MainActor (SBJAICommandSelection) throws -> SBJAICommandDestination
    public let validate: @MainActor (SBJAICommandRequest) throws -> Void
    public let authorize: @MainActor (SBJAICommandRequest) -> Bool
    public let dispatch: @MainActor (SBJAICommandRequest, @escaping Completion) -> Void

    public init(resolve: @escaping @MainActor (SBJAICommandSelection) throws -> SBJAICommandDestination,
                validate: @escaping @MainActor (SBJAICommandRequest) throws -> Void,
                authorize: @escaping @MainActor (SBJAICommandRequest) -> Bool,
                dispatch: @escaping @MainActor (SBJAICommandRequest, @escaping Completion) -> Void) {
        self.resolve = resolve
        self.validate = validate
        self.authorize = authorize
        self.dispatch = dispatch
    }
}

/// An explicit command review and dispatch boundary, independent of document snapshots,
/// persistence, language-model tools, and conversation cancellation.
@MainActor
@Observable
public final class SBJAICommandExecution {
    public enum State: Equatable, Sendable {
        case idle
        case awaitingApproval(SBJAICommandRequest)
        case awaitingAcknowledgment(SBJAICommandRequest)
        case uncertain(SBJAICommandRequest, String)
        case completed(SBJAICommandRequest, SBJAICommandAcknowledgment)
        case rejected(SBJAICommandRequest)
    }

    public enum Failure: LocalizedError, Equatable {
        case busy, duplicate, unauthorized, invalidRequest, noMatchingProposal, stale
        public var errorDescription: String? {
            switch self {
            case .busy: "A command is awaiting approval or resolution."
            case .duplicate: "This command identifier has already been reviewed."
            case .unauthorized: "The application has not authorized this command."
            case .invalidRequest: "The command or its destination is invalid."
            case .noMatchingProposal: "This command is no longer awaiting approval."
            case .stale: "The source document or request has changed. Request the command again."
            }
        }
    }

    public private(set) var state: State = .idle {
        didSet { recordAuditState() }
    }
    @ObservationIgnored private var auditObserver: (id: UUID, record: @MainActor (String, String) -> Void)?

    /// Diagnostic observation only. A late acknowledgment is recorded against the
    /// original turn, never against a newer request or as a model-generated fact.
    func observeAudit(id: UUID, record: @escaping @MainActor (String, String) -> Void) {
        auditObserver = (id, record)
        recordAuditState()
    }

    private func recordAuditState() {
        guard let observer = auditObserver else { return }
        let request: SBJAICommandRequest
        let text: String
        let status: String
        switch state {
        case .idle: return
        case .awaitingApproval(let value):
            request = value
            text = "Actor prepared external command for human review. No dispatch.\nDestination: \(value.destination.name) / \(value.destination.target)\nResolved path: \(value.selection.resolvedPath)\nArguments: \(String(decoding: value.selection.arguments, as: UTF8.self))\nAcknowledgment timeout after dispatch: \(timeout)"
            status = "commandProposal"
        case .awaitingAcknowledgment(let value):
            request = value
            text = "Command approval accepted; entering dispatch and acknowledgment state. Execution is not yet established."
            status = "command awaiting acknowledgment"
        case .uncertain(let value, let reason):
            request = value
            text = "Device execution unknown: " + reason
            status = "command uncertain"
        case .completed(let value, let acknowledgment):
            request = value
            text = "Authoritative equipment acknowledgment: \(String(describing: acknowledgment))"
            status = "command acknowledged"
        case .rejected(let value):
            request = value
            text = "Command review rejected or invalidated; no dispatch."
            status = "command rejected"
        }
        guard request.id == observer.id else { return }
        observer.record(text, status)
    }
    private let handler: SBJAICommandHandler
    private let timeout: Duration
    private var reviewedIDs: Set<UUID> = []
    private var evaluating = false
    @ObservationIgnored private var deadlineTask: Task<Void, Never>?
    @ObservationIgnored private var approvalCheck: (@MainActor () -> Bool)?

    public var pendingReview: SBJAICommandRequest? {
        if case .awaitingApproval(let request) = state { return request }
        return nil
    }

    public init(handler: SBJAICommandHandler, timeout: Duration) {
        precondition(timeout > .zero, "Command acknowledgment timeout must be positive.")
        self.handler = handler
        self.timeout = timeout
    }

    /// Review never dispatches. IDs are single-use for the lifetime of this executor.
    /// Durable deduplication across executor/process lifetimes belongs to the host adapter.
    func propose(_ selection: SBJAICommandSelection, isCurrent: @escaping @MainActor () -> Bool) throws {
        guard !evaluating else { throw Failure.busy }
        switch state {
        case .awaitingApproval, .awaitingAcknowledgment, .uncertain: throw Failure.busy
        default: break
        }
        guard !reviewedIDs.contains(selection.id) else { throw Failure.duplicate }
        guard !selection.documentID.isEmpty, !selection.declarationPath.isEmpty,
              selection.declarationPath.count == selection.resolvedPath.count,
              selection.arguments.count <= 4096,
              let arguments = try? JSONSerialization.jsonObject(with: selection.arguments) as? [Any],
              arguments.count == selection.parameterNames.count else { throw Failure.invalidRequest }
        evaluating = true
        defer { evaluating = false }
        guard isCurrent() else { throw Failure.stale }
        let destination = try handler.resolve(selection)
        guard !destination.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !destination.target.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Failure.invalidRequest }
        let request = SBJAICommandRequest(selection: selection, destination: destination)
        try check(request)
        guard isCurrent() else { throw Failure.stale }
        reviewedIDs.insert(request.id)
        approvalCheck = isCurrent
        state = .awaitingApproval(request)
    }

    /// Explicit user approval of the exact request. Revalidate immediately before dispatch.
    public func approve(id: UUID) throws {
        guard !evaluating else { throw Failure.busy }
        guard case .awaitingApproval(let request) = state, request.id == id else { throw Failure.noMatchingProposal }
        evaluating = true
        defer { evaluating = false }
        do {
            guard approvalCheck?() == true else { throw Failure.stale }
            try check(request)
            guard approvalCheck?() == true else { throw Failure.stale }
        } catch {
            approvalCheck = nil
            state = .rejected(request)
            if auditObserver?.id == request.id { auditObserver?.record("Command approval failed: \(String(reflecting: error))", "command approval failed") }
            throw error
        }
        approvalCheck = nil
        state = .awaitingAcknowledgment(request)
        // Anchor the timeout before dispatch, not when the scheduled task starts.
        let deadline = ContinuousClock.now.advanced(by: timeout)
        deadlineTask = Task { [weak self] in
            do { try await ContinuousClock().sleep(until: deadline) } catch { return }
            self?.markUncertain(id: id, reason: "Acknowledgment timed out; execution is unknown.")
        }
        if auditObserver?.id == request.id { auditObserver?.record("Calling the host dispatch handler.", "command awaiting acknowledgment") }
        handler.dispatch(request) { [weak self] acknowledgment in
            self?.receive(id: id, acknowledgment: acknowledgment)
        }
    }

    public func reject(id: UUID) throws {
        guard !evaluating else { throw Failure.busy }
        guard case .awaitingApproval(let request) = state, request.id == id else { throw Failure.noMatchingProposal }
        approvalCheck = nil
        state = .rejected(request)
    }

    /// Cancel a review, not a physical operation. An already dispatched command is unaffected.
    func discardReview(id: UUID) {
        guard !evaluating, case .awaitingApproval(let request) = state, request.id == id else { return }
        approvalCheck = nil
        state = .rejected(request)
    }

    /// Stop waiting without claiming the device stopped. Block further commands until
    /// the host establishes the outcome. A late acknowledgment remains valid.
    public func stopWaiting(id: UUID) {
        markUncertain(id: id, reason: "Waiting stopped; execution is unknown.")
    }

    /// Host reconciliation after querying the device or other authoritative evidence.
    /// Never use a model-generated claim as an acknowledgment.
    public func reconcile(id: UUID, acknowledgment: SBJAICommandAcknowledgment) {
        guard case .uncertain(let request, _) = state, request.id == id else { return }
        receive(id: id, acknowledgment: acknowledgment)
    }

    private func check(_ request: SBJAICommandRequest) throws {
        guard handler.authorize(request) else { throw Failure.unauthorized }
        try handler.validate(request)
    }

    private func markUncertain(id: UUID, reason: String) {
        guard case .awaitingAcknowledgment(let request) = state, request.id == id else { return }
        deadlineTask?.cancel()
        deadlineTask = nil
        state = .uncertain(request, reason)
    }

    private func receive(id: UUID, acknowledgment: SBJAICommandAcknowledgment) {
        let request: SBJAICommandRequest
        switch state {
        case .awaitingAcknowledgment(let value), .uncertain(let value, _): request = value
        default: return
        }
        guard request.id == id else { return }
        deadlineTask?.cancel()
        deadlineTask = nil
        switch acknowledgment {
        case .indeterminate(let reason): state = .uncertain(request, reason)
        case .executed, .notExecuted: state = .completed(request, acknowledgment)
        }
    }
}
