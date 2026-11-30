#if canImport(CoreGraphics)
import CoreGraphics
import Testing
import SBJLocalization

@Test func rectanglesCompareOriginAndSizeWithinTolerance() {
    let rect = CGRect(x: 0, y: 0, width: 10, height: 20)
    #expect(rect.isApproximatelyEqual(to: CGRect(x: 0.5, y: 0, width: 10, height: 20), tolerance: 0.5))
    #expect(!rect.isApproximatelyEqual(to: CGRect(x: 0, y: 0, width: 10, height: 21), tolerance: 0.5))
}
#endif
