import Foundation
import Testing
@testable import SBJLocalization

struct GenericValueUtilitiesTests {
    @Test func setReplacementPreservesCollisionSemantics() {
        var values: Set<String> = ["one", "two"]
        let collisionRejected = !values.sbjReplace("one", with: "two")
        #expect(collisionRejected)
        #expect(values == ["one", "two"])
        let replaced = values.sbjReplace("one", with: "three")
        #expect(replaced)
        #expect(values == ["two", "three"])
        let sameValueAccepted = values.sbjReplace("three", with: "three")
        #expect(sameValueAccepted)
        let missingRejected = !values.sbjReplace("missing", with: "four")
        #expect(missingRejected)
    }

    @Test func smartUUIDParsingAcceptsCanonicalCompactAndBracedForms() {
        let expected = UUID(uuidString: "550E8400-E29B-41D4-A716-446655440000")!
        #expect("550E8400-E29B-41D4-A716-446655440000".sbjUUID == expected)
        #expect("550E8400E29B41D4A716446655440000".sbjUUID == expected)
        #expect("{550e8400-e29b-41d4-a716-446655440000}".sbjUUID == expected)
        #expect("not-a-uuid".sbjUUID == nil)
    }

    @Test func zeroUUIDAndData() {
        #expect(UUID.sbjZero.sbjIsZero)
        #expect(!UUID().sbjIsZero)
        #expect(Data().isZero)
        #expect(Data([0, 0]).isZero)
        #expect(!Data([0, 1]).isZero)
    }

    @Test func secondAndSingleBit() {
        #expect([Int]().second == nil)
        #expect([1].second == nil)
        #expect([1, 2, 3].second == 2)
        #expect(UInt8(0).singleBitValue == nil)
        #expect(UInt8(8).singleBitValue == 8)
        #expect(UInt8(9).singleBitValue == nil)
    }
}
