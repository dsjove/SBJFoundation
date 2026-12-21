import XCTest
@testable import IoTByJove

@MainActor
final class BLEUARTTests: XCTestCase {
	private let tx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx)
	private let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)

	func testOnlyCurrentRequestIsSentAndResponsesAdvanceFIFO() async throws {
		let broadcaster = TestBroadcaster()
		let uart = BLEUART(tx, rx, broadcaster)
		uart.connect()

		var responses: [Data?] = []
		uart.call(Data([1]), timeout: 1_000, response: { responses.append($0) })
		uart.call(Data([2]), timeout: 1_000, response: { responses.append($0) })

		try await awaitUART { broadcaster.sent.count == 1 }
		XCTAssertEqual(broadcaster.sent.map(\.data), [Data([1])])
		broadcaster.emit(Data([0xA1]), on: rx)
		try await awaitUART { responses.count == 1 && broadcaster.sent.count == 2 }
		XCTAssertEqual(responses, [Data([0xA1])])
		XCTAssertEqual(broadcaster.sent.map(\.data), [Data([1]), Data([2])])

		broadcaster.emit(Data([0xA2]), on: rx)
		try await awaitUART { responses.count == 2 }
		XCTAssertEqual(responses, [Data([0xA1]), Data([0xA2])])
	}

	func testQueuedDropKeyCoalescesToNewestWithoutReplacingActiveRequest() async throws {
		let broadcaster = TestBroadcaster()
		let uart = BLEUART(tx, rx, broadcaster)
		uart.connect()

		var active: Data?
		var replaced: Data??
		var newest: Data?

		uart.call(Data([1]), timeout: 1_000, dropKey: "motor", response: { active = $0 })
		uart.call(Data([2]), timeout: 1_000, dropKey: "motor", response: { replaced = .some($0) })
		uart.call(Data([3]), timeout: 1_000, dropKey: "motor", response: { newest = $0 })

		try await awaitUART { broadcaster.sent.count == 1 }
		XCTAssertEqual(broadcaster.sent.map(\.data), [Data([1])])
		try await awaitUART { replaced != nil }
		guard case .some(.none) = replaced else {
			return XCTFail("Expected the replaced request to complete with nil")
		}

		broadcaster.emit(Data([0xA1]), on: rx)
		try await awaitUART { active != nil && broadcaster.sent.count == 2 }
		XCTAssertEqual(active, Data([0xA1]))
		XCTAssertEqual(broadcaster.sent.map(\.data), [Data([1]), Data([3])])

		broadcaster.emit(Data([0xA3]), on: rx)
		try await awaitUART { newest != nil }
		XCTAssertEqual(newest, Data([0xA3]))
	}

	func testTimeoutAdvancesQueueAndOldTimeoutCannotExpireNextRequest() async throws {
		let broadcaster = TestBroadcaster()
		let uart = BLEUART(tx, rx, broadcaster)
		uart.connect()

		var firstCompleted = false
		var second: Data?
		uart.call(Data([1]), timeout: 20, response: { data in
			XCTAssertNil(data)
			firstCompleted = true
		})
		uart.call(Data([2]), timeout: 500, response: { second = $0 })

		try await awaitUART { firstCompleted && broadcaster.sent.count == 2 }
		XCTAssertTrue(firstCompleted)
		XCTAssertEqual(broadcaster.sent.map(\.data), [Data([1]), Data([2])])

		broadcaster.emit(Data([0x22]), on: rx)
		try await awaitUART { second != nil }
		XCTAssertEqual(second, Data([0x22]))
	}

	func testDisconnectFailsPendingRequestsAndStopsObservation() {
		let broadcaster = TestBroadcaster()
		let uart = BLEUART(tx, rx, broadcaster)
		uart.connect()

		var completions = 0
		uart.call(Data([1]), timeout: 1_000) { data in
			XCTAssertNil(data)
			completions += 1
		}
		uart.call(Data([2]), timeout: 1_000) { data in
			XCTAssertNil(data)
			completions += 1
		}

		uart.disconnect()
		XCTAssertEqual(completions, 2)
		broadcaster.emit(Data([0xFF]), on: rx)
		XCTAssertEqual(completions, 2)
	}

	func testAsyncParseCall() async throws {
		let broadcaster = TestBroadcaster()
		let uart = BLEUART(tx, rx, broadcaster)
		uart.connect()

		let task = Task { @MainActor in
			await uart.call(Data([0x10]), timeout: 1_000) { data in
				data.first.map(Int.init)
			}
		}

		try await awaitUART { broadcaster.sent.count == 1 }
		broadcaster.emit(Data([0x42]), on: rx)
		let r = await task.value
		XCTAssertEqual(r, 0x42)
	}
}
