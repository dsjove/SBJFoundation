import Foundation

/// Tracks dispatch separately from document state; cancellation never retries or reverses a command.
@MainActor
final class SBJCommandLifecycle {
    private var outstanding: UUID?
    private var consumed: Set<UUID> = []
    private var acknowledgments: [UUID: SBJAICommandAcknowledgment] = [:]
    func acknowledgment(for id: UUID) -> SBJAICommandAcknowledgment? { acknowledgments[id] }
    var observer: (@MainActor (UUID, SBJAICommandAcknowledgment) -> Void)?
    var canDispatch: Bool { outstanding == nil }

    func dispatch(_ request: SBJAICommandRequest, handler: SBJAICommandHandler) throws {
        guard canDispatch, consumed.insert(request.id).inserted else { throw SBJSchemaFailure.unauthorized }
        outstanding = request.id
        handler.send(request) { [self] acknowledgment in
            guard outstanding == request.id else { return }
            // Indeterminate outcomes block further dispatch until a definitive acknowledgment.
            if case .indeterminate = acknowledgment {} else { outstanding = nil }
            acknowledgments[request.id] = acknowledgment
            observer?(request.id, acknowledgment)
        }
    }
}
