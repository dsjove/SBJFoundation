import Foundation

/// Shared type-derived structural tree.
public enum SBJKeyPathSchema {
    public struct Node: Sendable, Hashable {
        public let title: String
        public var aliases: [String] = []
        public var tags: String = ""
        public let children: [Node]
        /// Unwrapped body type, for descriptive reusable definition labels only.
        public let bodyTypeName: String?
        public init(title: String, aliases: [String] = [], tags: String = "", children: [Node], bodyTypeName: String? = nil) {
            self.title = title; self.aliases = aliases; self.tags = tags; self.children = children; self.bodyTypeName = bodyTypeName
        }
    }

}
