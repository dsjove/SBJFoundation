import Foundation

/// Wait only for the observable event, never a presumed radio latency.
@MainActor
func awaitUART(_ ready: @MainActor () -> Bool) async throws {
	struct MissingUARTEvent: Error {}
	let deadline = ContinuousClock.now.advanced(by: .seconds(3))
	while !ready() {
		guard ContinuousClock.now < deadline else { throw MissingUARTEvent() }
		try Task.checkCancellation()
		await Task.yield()
	}
}
