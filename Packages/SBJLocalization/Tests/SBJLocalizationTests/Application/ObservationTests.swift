import Observation
import XCTest
@testable import SBJLocalization

@Observable
private final class ObservationFixture {
	var value = 0
}

final class ObservationTests: XCTestCase {
	@MainActor
	func testContextlessObservationRearmsAfterChange() async {
		let model = ObservationFixture()
		let first = expectation(description: "first change")
		let second = expectation(description: "second change")
		var received: [Int] = []

		let token = SBJLocalization.observeValue(of: model, \ObservationFixture.value, initialPush: false) { _, value in
			received.append(value)
			if value == 1 { first.fulfill() }
			if value == 2 { second.fulfill() }
		}

		model.value = 1
		await fulfillment(of: [first], timeout: 1.0)
		model.value = 2
		await fulfillment(of: [second], timeout: 1.0)

		XCTAssertTrue(received.contains(1))
		XCTAssertTrue(received.contains(2))
		token.cancel()
	}

	@MainActor
	func testCancellationSuppressesFutureDelivery() async {
		let model = ObservationFixture()
		let unexpected = expectation(description: "cancelled observer does not fire")
		unexpected.isInverted = true

		let token = SBJLocalization.observeValue(of: model, \ObservationFixture.value, initialPush: false) { _, _ in
			unexpected.fulfill()
		}
		token.cancel()
		model.value = 1

		await fulfillment(of: [unexpected], timeout: 0.1)
	}

	@MainActor
	func testReleasedTokenStopsObservation() async {
		let model = ObservationFixture()
		let unexpected = expectation(description: "released token does not deliver")
		unexpected.isInverted = true
		var token: ObserveToken? = SBJLocalization.observeValue(of: model, \ObservationFixture.value, initialPush: false) { _, _ in
			unexpected.fulfill()
		}
		weak let weakToken = token
		token = nil
		XCTAssertNil(weakToken)
		model.value = 1
		await fulfillment(of: [unexpected], timeout: 0.1)
	}

	@MainActor
	func testCallbackMutationIsObserved() async {
		let model = ObservationFixture()
		let delivered = expectation(description: "callback mutation delivered")
		let token = SBJLocalization.observeValue(of: model, \ObservationFixture.value) { source, value in
			if value == 0 { source.value = 1 }
			if value == 1 { source.value = 2 }
			if value == 2 { delivered.fulfill() }
		}
		await fulfillment(of: [delivered], timeout: 1.0)
		token.cancel()
	}
}
