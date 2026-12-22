import Testing

/// A deadline for presentation state that cannot be awaited directly.
@MainActor
func waitForTestCondition(
	_ description: String,
	attempts: Int,
	sourceLocation: SourceLocation = #_sourceLocation,
	_ condition: @MainActor () -> Bool
) async throws {
	for _ in 0..<attempts {
		if condition() { return }
		try await Task.sleep(for: .milliseconds(5))
	}
	try #require(condition(), "Timed out waiting for \(description)", sourceLocation: sourceLocation)
}
