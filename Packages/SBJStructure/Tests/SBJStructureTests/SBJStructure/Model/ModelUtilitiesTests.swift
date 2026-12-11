import Foundation
import Testing
@testable import SBJStructure

private struct Snapshot: Codable, Equatable {
    var name: String
    var count: Int
}

private struct UnencodableSnapshot: Codable {
    enum Failure: Error { case encoding }
    func encode(to encoder: any Encoder) throws { throw Failure.encoding }
}

struct ModelUtilitiesTests {
    @Test func codingFailuresPropagate() {
        let value = UnencodableSnapshot()
        #expect(throws: UnencodableSnapshot.Failure.self) { try value.sbjCodableCopy() }
        #expect(throws: UnencodableSnapshot.Failure.self) { try value.sbjEncodedIsDifferent(from: value) }
    }

    @Test func codableSnapshotAndComparison() throws {
        let original = Snapshot(name: "one", count: 1)
        #expect(try original.sbjCodableCopy() == original)
        #expect(try !original.sbjEncodedIsDifferent(from: original))
        #expect(try original.sbjEncodedIsDifferent(from: Snapshot(name: "one", count: 2)))
    }
}
