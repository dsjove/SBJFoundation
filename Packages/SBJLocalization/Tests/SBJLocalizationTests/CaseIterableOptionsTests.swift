import Testing
@testable import SBJLocalization

private enum ExampleOption: String, CaseIterable { case first, second }
private enum EmptyOption: Hashable, CaseIterable {
    static var allCases: [Self] { [] }
}

struct CaseIterableOptionsTests {
    @Test func dynamicallyRecoversHashableCases() {
        #expect(sbjCaseIterableOptions(for: ExampleOption.self) == [.first, .second])
        #expect(sbjCaseIterableOptions(for: Int.self) == nil)
        #expect(sbjCaseIterableOptions(for: EmptyOption.self) == nil)
    }
}
