import Foundation

public struct SBJAssistantDocument<Root> {
	public let id: String
	public let revision: Int
	public let content: Root
	public let allowsEditing: Bool

	public init(id: String, revision: Int, content: Root, allowsEditing: Bool) {
		self.id = id
		self.revision = revision
		self.content = content
		self.allowsEditing = allowsEditing
	}
}
