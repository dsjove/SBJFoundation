import Foundation
import Testing
@testable import SBJStructure

private struct Snapshot: Codable, Equatable {
    var name: String
    var count: Int
}

struct ModelUtilitiesTests {
    @Test func codableSnapshotAndComparison() {
        let original = Snapshot(name: "one", count: 1)
        #expect(original.sbjCodableCopy() == original)
        #expect(!original.sbjEncodedIsDifferent(from: original))
        #expect(original.sbjEncodedIsDifferent(from: Snapshot(name: "one", count: 2)))
    }
}
