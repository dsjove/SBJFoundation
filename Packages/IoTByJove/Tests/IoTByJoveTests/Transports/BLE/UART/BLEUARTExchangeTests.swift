import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLEUARTExchangeTests: XCTestCase {
	private let tx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx)
	private let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)

	func testWriteOnlyAdvancesWithoutFeedbackAndFilterIgnoresLateStatus() async throws {
		let link = TestBroadcaster()
		let uart = BLEUART(tx, rx, link)
		uart.connect()
		defer { uart.disconnect() }
		var outcomes: [BLEUARTOutcome] = []
		uart.submit(Data([1]), timeout: 10_000, expectation: .writeOnly) { outcomes.append($0) }
		uart.submit(Data([2]), timeout: 10_000, expectation: .matching { $0.count == 2 }) {
			outcomes.append($0)
		}
		try await awaitUART { link.sent.count == 2 && outcomes.count == 1 }
		XCTAssertEqual(outcomes, [.sent])
		link.emit(Data([0]), on: rx)
		link.emit(Data([7, 8]), on: rx)
		try await awaitUART { outcomes.count == 2 }
		XCTAssertEqual(outcomes, [.sent, .response(Data([7, 8]))])
	}

	func testReplacementDisconnectAndAdmissionAreDistinct() async throws {
		let link = TestBroadcaster()
		let uart = BLEUART(tx, rx, link)
		let invalid = await uart.exchange(Data())
		let offline = await uart.exchange(Data([1]))
		XCTAssertEqual(invalid, .invalidRequest)
		XCTAssertEqual(offline, .unavailable)
		uart.connect()
		var outcomes: [BLEUARTOutcome] = []
		for value: UInt8 in [1, 2, 3] {
			uart.submit(Data([value]), timeout: 10_000, dropKey: "speed") { outcomes.append($0) }
		}
		try await awaitUART { outcomes == [.replaced] }
		uart.disconnect()
		XCTAssertEqual(outcomes, [.replaced, .disconnected, .disconnected])
	}

	func testWriteOnlyRequiresItsOwnTransportCompletion() async {
		let input = AsyncStream<BLECentralInput>.makeStream()
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let key = BLEUARTKey(session: BLESessionID(peripheral: UUID()), feedback: BLEAddress(rx))
		let lane = BLEUARTLane(key: key, input: input.continuation)
		let owner = UUID()
		func request(_ byte: UInt8) -> BLEUARTRequest {
			BLEUARTRequest(
				owner: owner,
				write: BLEWrite(address: BLEAddress(tx), payload: Data([byte]), mode: .withResponse),
				timeout: .seconds(60),
				dropKey: nil,
				results: replies.continuation,
				expectation: .writeOnly,
				submissionTimeout: nil
			)
		}
		let first = request(1)
		let next = request(2)
		XCTAssertEqual(lane.advance(.enqueue(first)), first.write)
		XCTAssertNil(lane.advance(.enqueue(next)))
		XCTAssertNil(lane.advance(.feedback(Data([0]))))
		XCTAssertNil(lane.advance(.sent(next.write.id)))
		XCTAssertEqual(lane.advance(.acknowledged(first.write.id)), next.write)
		XCTAssertNil(lane.advance(.sent(first.write.id)))
		XCTAssertNil(lane.advance(.failed(next.write.id, .notSent(.unsupported))))
		XCTAssertTrue(lane.idle)
		lane.close(.disconnected)
		replies.continuation.finish()
		var outcomes: [BLEUARTOutcome] = []
		for await reply in replies.stream { outcomes.append(reply.outcome) }
		XCTAssertEqual(outcomes, [.acknowledged, .writeFailed(.notSent(.unsupported))])
	}

	func testRejectedPacketsDoNotPostponeTimeout() async throws {
		let link = TestBroadcaster()
		let uart = BLEUART(tx, rx, link)
		uart.connect()
		defer { uart.disconnect() }
		var result: BLEUARTOutcome?
		uart.submit(Data([1]), timeout: 500, expectation: .matching { _ in false }) { result = $0 }
		try await awaitUART { link.sent.count == 1 }
		link.emit(Data([9]), on: rx)
		try await awaitUART { result != nil }
		XCTAssertEqual(result, .timedOut)
	}
}
