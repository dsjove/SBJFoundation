#if canImport(CoreGraphics)
import CoreGraphics

public extension CGRect {
	func isApproximatelyEqual(to other: CGRect, tolerance: CGFloat) -> Bool {
		abs(minX - other.minX) <= tolerance
			&& abs(minY - other.minY) <= tolerance
			&& abs(width - other.width) <= tolerance
			&& abs(height - other.height) <= tolerance
	}
}
#endif
