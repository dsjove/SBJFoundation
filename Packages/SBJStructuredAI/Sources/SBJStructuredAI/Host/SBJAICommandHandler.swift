import SBJStructuredSemantics
import Foundation
import SBJStructure

/// Validated structural method selection, not a physical destination.
public struct SBJAICommandSelection: Sendable, Identifiable {
    public let id: UUID
    public let documentID: String
    public let revision: Int
    public let method: SBJStructuralSemanticMethod
    public let instancePath: [String]
    public let receiverIdentityPath: [String]
    public let receiverIsPositional: Bool
    /// Ordered, signature-validated JSON argument array.
    public let arguments: Data
}

/// The host resolves stable destinations; display names are not identities.
public struct SBJAICommandDestination: Sendable, Equatable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

public struct SBJAICommandRequest: Sendable, Identifiable {
    public let selection: SBJAICommandSelection
    public let destination: SBJAICommandDestination
    public var id: UUID { selection.id }
}

/// Acknowledgment is not inferred from a timeout or conversation cancellation.
public enum SBJAICommandAcknowledgment: Sendable, Equatable {
    case executed(String)
    case notExecuted(String)
    case indeterminate(String)
}

/// Resolve, validate and authorize without side effects. Dispatch only after
/// explicit review and revalidation. Use the request ID as an idempotency key.
/// A completion may arrive after inference cancellation or a new conversation.
@MainActor
public struct SBJAICommandHandler {
    public typealias Resolve = @MainActor (SBJAICommandSelection) throws -> SBJAICommandDestination
    public typealias Validate = @MainActor (SBJAICommandRequest) throws -> Void
    public typealias Authorize = @MainActor (SBJAICommandRequest) -> Bool
    public typealias Completion = @MainActor @Sendable (SBJAICommandAcknowledgment) -> Void
    public typealias Dispatch = @MainActor (SBJAICommandRequest, @escaping Completion) -> Void

    private let resolve: Resolve
    private let validate: Validate
    private let authorize: Authorize
    private let dispatch: Dispatch
    private let requiresReview: @MainActor (SBJAICommandRequest) -> Bool

    public init(resolve: @escaping Resolve, validate: @escaping Validate,
                authorize: @escaping Authorize, dispatch: @escaping Dispatch,
                requiresReview: @escaping @MainActor (SBJAICommandRequest) -> Bool = { _ in true }) {
        self.requiresReview = requiresReview
        self.resolve = resolve
        self.validate = validate
        self.authorize = authorize
        self.dispatch = dispatch
    }
}

extension SBJAICommandHandler {
    func prepare(_ selection: SBJAICommandSelection) throws -> SBJAICommandRequest {
        let request = SBJAICommandRequest(selection: selection, destination: try resolve(selection))
        try revalidate(request)
        return request
    }
    func revalidate(_ request: SBJAICommandRequest) throws {
        guard try resolve(request.selection) == request.destination else { throw SBJSchemaFailure.unauthorized }
        try validate(request)
        guard authorize(request) else { throw SBJSchemaFailure.unauthorized }
    }
    func needsReview(_ request: SBJAICommandRequest) -> Bool { requiresReview(request) }
    func send(_ request: SBJAICommandRequest, completion: @escaping Completion) { dispatch(request, completion) }
}
