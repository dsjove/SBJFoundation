import SBJStructure

/// Host-owned document state. Revisions must change whenever relevant content changes.
public struct SBJAIDocument<Root> {
    public let id: String
    public let revision: Int
    public let content: Root
    public let isolation: SBJStructuralIsolation<Root>
    public let allowsEditing: Bool

    public init(id: String, revision: Int, content: Root,
                isolation: SBJStructuralIsolation<Root>, allowsEditing: Bool) {
        self.id = id
        self.revision = revision
        self.content = content
        self.isolation = isolation
        self.allowsEditing = allowsEditing
    }

    /// A live read-only document. No detached invocation or mutation is permitted.
    public init(id: String, revision: Int, content: Root) {
        self.init(id: id, revision: revision, content: content,
                  isolation: SBJStructuralIsolation<Root> { _ in throw SBJSchemaFailure.unauthorized },
                  allowsEditing: false)
    }

}

/// Application Information Source configuration. A type-only host has no live
/// access or execution capability. A live host must atomically compare the
/// expected document and commit, or throw. Persistence belongs to the host.
public enum SBJAIMutationAuthorization: Sendable, Equatable {
    case prohibited, review, automatic
}

@MainActor
public struct SBJAIHost<Root> {
    public typealias Read = @MainActor () -> SBJAIDocument<Root>?
    public typealias Commit = @MainActor (Root, SBJAIDocument<Root>) throws -> Void

    /// Side-effect-free permission to propose or invoke a declared method.
    /// External commands additionally require a dispatch contract and host-selected review policy.
    public typealias AuthorizeMethod = @MainActor (SBJStructuralSemanticMethod, SBJStructuralMethodEffect) -> Bool

    let commands: SBJAICommandHandler?
    func permitsCommand(_ method: SBJStructuralSemanticMethod) -> Bool { authorizeMethod(method, .externalCommand) }
    var supportsCommands: Bool { commands != nil }
    private let authorizeMethod: AuthorizeMethod
    private let read: Read?
    // The internal bridge will use these explicit capability boundaries.
    let schemaType: Root.Type?
    var supportsRuntimeAccess: Bool { read != nil }
    private let commit: Commit?
    private let mutationAuthorization: @MainActor (SBJAIReview?) -> SBJAIMutationAuthorization
    var mutationEnabled: Bool { supportsCommit && mutationAuthorization(nil) != .prohibited }
    func authorizeMutation(_ review: SBJAIReview) -> SBJAIMutationAuthorization { mutationAuthorization(review) }
    func permitsMutation(_ method: SBJStructuralSemanticMethod) -> Bool { authorizeMethod(method, .documentMutation) }
    func commitCandidate(_ candidate: Root, expected: SBJAIDocument<Root>) throws {
        guard let commit else { throw SBJSchemaFailure.unauthorized }; try commit(candidate, expected)
    }
    var supportsCommit: Bool { commit != nil }

    func readDocument() -> SBJAIDocument<Root>? { read?() }

    func permitsCalculation(_ method: SBJStructuralSemanticMethod) -> Bool {
        authorizeMethod(method, .calculation)
    }

    public init(read: @escaping Read, commit: Commit? = nil,
                authorizeMethod: @escaping AuthorizeMethod = { _, _ in false },
                commands: SBJAICommandHandler? = nil,
                mutationAuthorization: @escaping @MainActor (SBJAIReview?) -> SBJAIMutationAuthorization = { _ in .review }) {
        self.mutationAuthorization = mutationAuthorization
        schemaType = Root.self
        self.commands = commands
        self.authorizeMethod = authorizeMethod
        self.read = read
        self.commit = commit
    }

    /// Expose compile-time structure without granting access to any instance.
    public init(type: Root.Type) {
        schemaType = type
        read = nil
        commit = nil
        mutationAuthorization = { _ in .prohibited }
        authorizeMethod = { _, _ in false }
        commands = nil
    }

    /// A general conversational assistant without an application Information Source.
    public init() where Root == Void {
        schemaType = nil
        read = nil
        commit = nil
        mutationAuthorization = { _ in .prohibited }
        authorizeMethod = { _, _ in false }
        commands = nil
    }
}
