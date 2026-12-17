public extension Comparable {
	/// Returns the nearest bound for values outside the inclusive range.
	func clamped(to range: ClosedRange<Self>) -> Self {
		Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
	}
}
