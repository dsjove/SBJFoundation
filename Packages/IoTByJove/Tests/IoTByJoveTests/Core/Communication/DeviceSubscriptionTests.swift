import XCTest
import IoTByJove

@MainActor
final class DeviceSubscriptionTests: XCTestCase {
	func testRepeatedCancellationRunsCleanupOnce() {
		var calls = 0
		let subscription = DeviceSubscription { calls += 1 }
		subscription.cancel()
		subscription.cancel()
		XCTAssertEqual(calls, 1)
	}
}
