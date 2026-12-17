import Testing
import SBJLocalization

struct ComparableClampedTests {
	@Test func signedAndUnsignedBounds() {
		#expect(Int16.min.clamped(to: -255...255) == -255)
		#expect(Int16.max.clamped(to: -255...255) == 255)
		#expect(UInt8.zero.clamped(to: 1...7) == 1)
		#expect(UInt8.max.clamped(to: 1...7) == 7)
		#expect(Int8(-4).clamped(to: -7...7) == -4)
		#expect(42.clamped(to: 3...3) == 3)
	}

	@Test func genericComparableValues() {
		func limit<T: Comparable>(_ value: T, to bounds: ClosedRange<T>) -> T {
			value.clamped(to: bounds)
		}
		#expect(limit("a", to: "b"..."f") == "b")
		#expect(limit("f", to: "b"..."f") == "f")
		#expect(limit(Double.infinity, to: -1...1) == 1)
		#expect(limit(-0.25, to: -1...1) == -0.25)
	}
}
