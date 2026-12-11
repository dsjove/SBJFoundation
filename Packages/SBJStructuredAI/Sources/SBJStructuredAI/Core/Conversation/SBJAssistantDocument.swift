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
