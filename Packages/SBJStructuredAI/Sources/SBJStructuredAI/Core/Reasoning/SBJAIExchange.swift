import Foundation

/// A typed continuation from the deterministic actor. Descriptive text is
/// diagnostic data, never a substitute for the structured result or authority.
public struct SBJAIExchange: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable {
        case structurePage, memberPage, semanticSearch, recovery
    }
    public struct Member: Codable, Sendable, Equatable {
        public let key: String
        public let title: String?
    }
    public struct Page: Codable, Sendable, Equatable {
        public let path: [String]
        public let offset: Int
        public let total: Int
        public let nextOffset: Int?
        public let declarationPaths: [[String]]?
        public let members: [Member]?
        public let unaddressable: Int?
    }
    public let kind: Kind
    public let page: Page?
    public let candidateCount: Int?
    public let diagnostic: String?

    init(kind: Kind, page: Page?, candidateCount: Int?, diagnostic: String?) {
        self.kind = kind
        self.page = page
        self.candidateCount = candidateCount
        self.diagnostic = diagnostic
    }
}
