import Foundation

/// Shared type-derived structural tree.
public enum SBJKeyPathSchema {
    public struct Node: Sendable, Hashable {
        public let title: String
        public var aliases: [String] = []
        public var tags: String = ""
        public let children: [Node]
        public init(title: String, aliases: [String] = [], tags: String = "", children: [Node]) {
            self.title = title; self.aliases = aliases; self.tags = tags; self.children = children
        }
    }

}
