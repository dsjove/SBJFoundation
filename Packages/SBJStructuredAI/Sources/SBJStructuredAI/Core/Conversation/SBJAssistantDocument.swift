import Foundation
import SBJStructure

public struct SBJAssistantDocument<Root> {
	public let id: String
	public let revision: Int
	public let content: Root
	public let allowsEditing: Bool
    public let isolation: SBJStructuralIsolation<Root>

	public init(
		id: String, revision: Int,
		content: Root,
		isolation: SBJStructuralIsolation<Root> = .valueSemantic,
		allowsEditing: Bool
	) {
		self.id = id
		self.revision = revision
		self.content = content
        self.isolation = isolation
		self.allowsEditing = allowsEditing
	}

    func detached() throws -> Self {
        .init(id: id, revision: revision, content: try isolation.snapshot(of: content), isolation: isolation, allowsEditing: allowsEditing)
    }
}

/// Live access to application-owned structural content. Commit is synchronous so
/// the owner can compare the expected snapshot and replace content atomically.
/// Storage and subsequent saving are the owner's responsibility.
@MainActor
public struct SBJAssistantDocumentAccess<Root> {
    public typealias Read = @MainActor () -> SBJAssistantDocument<Root>?
    public typealias Commit = @MainActor (_ content: Root, _ expected: SBJAssistantDocument<Root>) throws -> Void

    public let read: Read
    let commit: Commit?
    public var supportsCommit: Bool { commit != nil }

    public init(read: @escaping Read, commit: @escaping Commit) {
        self.read = read
        self.commit = commit
    }

    private init(readOnly read: @escaping Read) {
        self.read = read
        self.commit = nil
    }

    public static func readOnly(read: @escaping Read) -> Self {
        .init(readOnly: read)
    }
}
