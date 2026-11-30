import Foundation
import Testing
@testable import SBJLocalization

@Suite("Comparable collection presentation ordering")
struct SBJCollectionPresentationSortingTests {
    @Test("set presentation orders comparable elements without mutating the set")
    func setPresentationOrder() {
        let values: Set<Int> = [2, 4, 1]
        #expect(values.sortedForPresentation(direction: .ascending) == [1, 2, 4])
        #expect(values.sortedForPresentation(direction: .descending) == [4, 2, 1])
        #expect(values == Set([2, 4, 1]))
    }

    @Test("dictionary value presentation breaks equal values by key")
    func dictionaryValueOrder() {
        let values = ["b": 2, "a": 2, "c": 1]
        #expect(values.sortedForPresentation(direction: .ascending, by: .value).map(\.key) == ["c", "a", "b"])
        #expect(values.sortedForPresentation(direction: .descending, by: .value).map(\.key) == ["b", "a", "c"])
        #expect(values.sortedForPresentation(direction: .ascending, by: .key).map(\.key) == ["a", "b", "c"])
        #expect(values.count == 3)
    }
    @Test func returnsFirstViolationWithoutSorting() {
        let values = [1, 2, 2, 7, 4, 3]
        #expect(values.firstOutOfOrderIndex(direction: .ascending) == 4)
        #expect(values == [1, 2, 2, 7, 4, 3])
        #expect([9, 8, 8, 3].firstOutOfOrderIndex(direction: .descending) == nil)
        #expect([9, 8, 10, 3].firstOutOfOrderIndex(direction: .descending) == 2)
    }
}
