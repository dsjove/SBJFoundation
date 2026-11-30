import Foundation
import Testing
@testable import SBJFileResources

struct URLParsingTests {
    @Test func smartURLParsingIsPermissiveAndTrimsWhitespace() {
        #expect(" https://example.com/path ".sbjURL?.absoluteString == "https://example.com/path")
        #expect("mailto:test@example.com".sbjURL?.scheme == "mailto")
        #expect("relative/path".sbjURL?.relativeString == "relative/path")
        #expect("example.com".sbjURL?.relativeString == "example.com")
    }
}
