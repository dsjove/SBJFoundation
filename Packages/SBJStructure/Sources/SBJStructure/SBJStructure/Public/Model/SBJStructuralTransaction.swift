import Foundation
import SBJLocalization

/// The host changes the revision whenever relevant logical state changes.
public struct SBJStructuralDocumentRevision: Hashable, Sendable {
    public let documentID: String
    public let revision: Int

    public init(documentID: String, revision: Int) {
        self.documentID = documentID
        self.revision = revision
    }
}

/// A host-owned snapshot. A writable snapshot requires explicit detachment.
public struct SBJStructuralDocument<Root> {
    public let id: String
    public let revision: Int
    public let content: Root
    public let isolation: SBJStructuralIsolation<Root>
    public let allowsEditing: Bool
    public var version: SBJStructuralDocumentRevision { .init(documentID: id, revision: revision) }

    public init(id: String, revision: Int, content: Root,
                isolation: SBJStructuralIsolation<Root>, allowsEditing: Bool) {
        self.id = id
        self.revision = revision
        self.content = content
        self.isolation = isolation
        self.allowsEditing = allowsEditing
    }

    public init(id: String, revision: Int, content: Root) {
        self.init(id: id, revision: revision, content: content,
                  isolation: .init { _ in throw SBJStructuralTransactionError.prohibited },
                  allowsEditing: false)
    }
}

public enum SBJStructuralMutationAuthorization: Sendable, Equatable {
    case prohibited, review, automatic
}

public enum SBJStructuralReviewDecision: Sendable, Equatable {
    case approve, reject
}

/// Evidence is detached from the private candidate. Treat reference values as
/// read-only. The proposal ID authorizes only the exact staged candidate.
public struct SBJStructuralTransactionProposal {
    public let id: UUID
    public let basedOn: SBJStructuralDocumentRevision
    public let differences: [SBJStructuralDifference]
}

public struct SBJStructuralTransactionReceipt: Sendable, Equatable {
    public enum Disposition: Sendable, Equatable {
        case rejected
        case committed(SBJStructuralDocumentRevision)
    }
    public let proposalID: UUID
    public let disposition: Disposition
}

public enum SBJStructuralTransactionResult {
    case awaitingReview(SBJStructuralTransactionProposal)
    case receipt(SBJStructuralTransactionReceipt)
}

public enum SBJStructuralTransactionError: Error, Equatable, Sendable {
    case prohibited
    case busy
    case unknownProposal
    case staleRevision(expected: SBJStructuralDocumentRevision, actual: SBJStructuralDocumentRevision?)
    case changedWithoutRevision
    case noObservableChanges
    case indeterminateDifferences
    case unsupportedRoot
    /// The commit was invoked, but acceptance could not be established. Reconcile
    /// with the host before creating a new coordinator; never retry automatically.
    case commitIndeterminate
}

/// A host failure after commit starts does not establish rollback. Preserve the
/// original error for diagnostics while requiring reconciliation before retry.
public struct SBJStructuralCommitFailure: Error {
    public let underlyingError: any Error

    public init(underlyingError: any Error) {
        self.underlyingError = underlyingError
    }
}

extension SBJStructuralCommitFailure: LocalizedError {
    public var errorDescription: String? {
        underlyingError.localizedDescription
    }
}

/// The commit must atomically compare identity, revision and expected state,
/// persist the candidate, publish accepted content and advance the revision.
/// Await durable acceptance before returning. The host must serialize or reserve
/// the document across suspension, including edits outside this coordinator.
/// A rejecting commit must not change the document. Read must expose accepted
/// state immediately upon return. Authorization and operation checks are effect-free.
public struct SBJStructuralTransactionHost<Root> {
    public typealias Read = () -> SBJStructuralDocument<Root>?
    public typealias Commit = nonisolated(nonsending) (Root, SBJStructuralDocument<Root>) async throws -> Void
    public typealias Authorize = (SBJStructuralTransactionProposal?) -> SBJStructuralMutationAuthorization

    fileprivate let read: Read
    fileprivate let commit: Commit?
    fileprivate let authorize: Authorize

    public init(read: @escaping Read, commit: Commit? = nil,
                authorize: @escaping Authorize = { _ in .review }) {
        self.read = read
        self.commit = commit
        self.authorize = authorize
    }
}

/// Coordinates one isolated structural transaction at a time, without requiring
/// persistent document management for other structural operations. The caller
/// supplies typed transforms and any independent operation-level authorization.
/// No presentation, address resolution, external commands or persistence here.
/// Like the isolation contract, this coordinator is not Sendable. Confine it
/// and its callbacks to one caller-owned isolation domain. Reentrancy is rejected
/// throughout asynchronous commit; this is not a lock for concurrent callers.
public final class SBJStructuralTransaction<Root> {
    private struct Pending {
        let id: UUID
        let version: SBJStructuralDocumentRevision
        let original: Root
        let candidate: Root
        let isolation: SBJStructuralIsolation<Root>
        let authorizeOperation: () -> Bool
    }

    private let host: SBJStructuralTransactionHost<Root>
    private let options: SBJTraversalOptions
    private var pending: Pending?
    private var busy = false
    public private(set) var hasIndeterminateCommit = false

    public init(host: SBJStructuralTransactionHost<Root>, options: SBJTraversalOptions) {
        self.host = host
        self.options = options
    }

    /// An expected version is required because the caller may have selected a
    /// position or other revision-sensitive target before initiating the operation.
    /// The transform may only modify detached state and must not perform effects.
    nonisolated(nonsending) public func stage(expected: SBJStructuralDocumentRevision,
                      authorizeOperation: @escaping () -> Bool = { true },
                      transform: (Root) throws -> Root) async throws -> SBJStructuralTransactionResult {
        try begin()
        defer { busy = false }
        guard pending == nil else { throw SBJStructuralTransactionError.busy }
        try Task.checkCancellation()
        guard host.commit != nil, host.authorize(nil) != .prohibited, authorizeOperation() else {
            throw SBJStructuralTransactionError.prohibited
        }
        let current = try currentDocument(expected: expected, original: nil)
        guard current.content is any SBJStructuralComparable,
              current.content is any SBJStructured || current.content is any SBJStructuredEnum else {
            throw SBJStructuralTransactionError.unsupportedRoot
        }
        let (original, candidate) = try SBJStructuralMutation.detachedCandidate(
            current.content, isolation: current.isolation, transform: transform)
        let staged = Pending(id: UUID(), version: expected, original: original,
                             candidate: candidate, isolation: current.isolation,
                             authorizeOperation: authorizeOperation)
        let proposal = try evidence(for: staged)
        let policy = host.authorize(proposal)
        guard policy != .prohibited else { throw SBJStructuralTransactionError.prohibited }
        _ = try currentDocument(expected: expected, original: original)
        if policy == .automatic {
            return .receipt(try await commit(staged, automatic: true))
        }
        pending = staged
        // Authorization received its own detached evidence, not this copy.
        do {
            return .awaitingReview(try evidence(for: staged))
        } catch {
            pending = nil
            throw error
        }
    }

    /// A consumer may retrieve fresh detached evidence without exposing the
    /// actual candidate. A failed retrieval does not consume the proposal.
    public func pendingProposal() throws -> SBJStructuralTransactionProposal? {
        try begin()
        defer { busy = false }
        guard let pending else { return nil }
        return try evidence(for: pending)
    }

    nonisolated(nonsending) public func resolve(_ id: UUID, decision: SBJStructuralReviewDecision) async throws -> SBJStructuralTransactionReceipt {
        try begin()
        defer { busy = false }
        guard let staged = pending, staged.id == id else { throw SBJStructuralTransactionError.unknownProposal }
        pending = nil // Consume before invoking host code, even when commit fails.
        if decision == .reject { return .init(proposalID: id, disposition: .rejected) }
        return try await commit(staged, automatic: false)
    }

    private func begin() throws {
        guard !busy else { throw SBJStructuralTransactionError.busy }
        guard !hasIndeterminateCommit else { throw SBJStructuralTransactionError.commitIndeterminate }
        busy = true
    }

    private func currentDocument(expected: SBJStructuralDocumentRevision,
                                 original: Root?) throws -> SBJStructuralDocument<Root> {
        let current = host.read()
        guard let current, current.version == expected else {
            throw SBJStructuralTransactionError.staleRevision(expected: expected, actual: current?.version)
        }
        guard current.allowsEditing else { throw SBJStructuralTransactionError.prohibited }
        if let original, !SBJStructuralCompare.equals(current.content, original) {
            throw SBJStructuralTransactionError.changedWithoutRevision
        }
        return current
    }

    private func evidence(for staged: Pending) throws -> SBJStructuralTransactionProposal {
        let before = try staged.isolation.snapshot(of: staged.original)
        let after = try staged.isolation.snapshot(of: staged.candidate)
        // The root may be held in a generic consumer without a static structural
        // constraint. Only the existing supported projections are admitted.
        func structure<T: SBJStructured>(_ old: T) throws -> [SBJStructuralDifference] {
            guard let new = after as? T else { throw SBJStructuralTransactionError.unsupportedRoot }
            return SBJStructuralDifferences.between(old, new, options: options)
        }
        func enumeration<T: SBJStructuredEnum>(_ old: T) throws -> [SBJStructuralDifference] {
            guard let new = after as? T else { throw SBJStructuralTransactionError.unsupportedRoot }
            return SBJStructuralDifferences.between(old, new, options: options)
        }
        let differences: [SBJStructuralDifference]
        if let root = before as? any SBJStructured {
            differences = try structure(root)
        } else if let root = before as? any SBJStructuredEnum {
            differences = try enumeration(root)
        } else {
            throw SBJStructuralTransactionError.unsupportedRoot
        }
        guard !differences.isEmpty else { throw SBJStructuralTransactionError.noObservableChanges }
        guard !differences.contains(where: { $0.kind == .indeterminate }) else {
            throw SBJStructuralTransactionError.indeterminateDifferences
        }
        return .init(id: staged.id, basedOn: staged.version, differences: differences)
    }

    nonisolated(nonsending) private func commit(_ staged: Pending, automatic: Bool) async throws -> SBJStructuralTransactionReceipt {
        _ = try currentDocument(expected: staged.version, original: staged.original)
        guard let commit = host.commit, host.authorize(nil) != .prohibited,
              staged.authorizeOperation() else { throw SBJStructuralTransactionError.prohibited }
        let policy = host.authorize(try evidence(for: staged))
        guard policy != .prohibited, !automatic || policy == .automatic else {
            throw SBJStructuralTransactionError.prohibited
        }
        try SBJInvariantCheck.validate(staged.candidate, at: .root)
        let candidate = try staged.isolation.snapshot(of: staged.candidate)
        // Keep the comparison witness private even if persistence retains or
        // mutates the candidate it receives. Recheck after all policy callbacks.
        let current = try currentDocument(expected: staged.version, original: staged.original)
        let expectedContent = try staged.isolation.snapshot(of: staged.original)
        let expected = SBJStructuralDocument(id: current.id, revision: current.revision,
                                             content: expectedContent, isolation: staged.isolation,
                                             allowsEditing: current.allowsEditing)
        // Cancellation before entering the host is not an uncertain commit.
        try Task.checkCancellation()
        do {
            try await commit(candidate, expected)
        } catch {
            // Even cancellation thrown by the host cannot establish rollback.
            hasIndeterminateCommit = true
            throw SBJStructuralCommitFailure(underlyingError: error)
        }
        // Once persistence returns, verify acceptance even if cancellation was
        // requested during the commit. Do not conceal a verified state change.
        do {
            guard let observed = host.read(), observed.id == staged.version.documentID,
                  observed.revision != staged.version.revision,
                  SBJStructuralCompare.equals(observed.content, staged.candidate) else {
                throw SBJStructuralTransactionError.commitIndeterminate
            }
            return .init(proposalID: staged.id, disposition: .committed(observed.version))
        } catch {
            // Readback could not establish acceptance.
            hasIndeterminateCommit = true
            throw SBJStructuralTransactionError.commitIndeterminate
        }
    }
}
