import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLEUARTContinuousInputTests: XCTestCase {
	private let tx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx)
	private let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)

	func testZeroUsesOrdinaryKeysWithoutOvertakingAnUnkeyedRead() async throws {
		let link = TestBroadcaster()
		let uart = BLEUART(tx, rx, link)
		uart.connect()
		defer { uart.disconnect() }

		var superseded: [Data?] = []
		var replies: [Data?] = []
		// Synthetic payloads identify the channel and requested value.
		uart.call(Data([1, 25]), timeout: 30_000, dropKey: "motor", response: { replies.append($0) })
		uart.call(Data([1, 75]), timeout: 30_000, dropKey: "motor", response: { superseded.append($0) })
		uart.call(Data([3]), timeout: 30_000, response: { replies.append($0) })
		uart.call(Data([2, 80]), timeout: 30_000, dropKey: "lighting", response: { superseded.append($0) })
		uart.call(Data([1, 0]), timeout: 30_000, dropKey: "motor", response: { replies.append($0) })
		uart.call(Data([2, 0]), timeout: 30_000, dropKey: "lighting", response: { replies.append($0) })

		try await awaitUART { superseded.count == 2 && link.sent.count == 1 }
		XCTAssertEqual(superseded, [nil, nil])
		let expected = [Data([1, 25]), Data([1, 0]), Data([3]), Data([2, 0])]
		for index in expected.indices {
			try await awaitUART { link.sent.count == index + 1 }
			XCTAssertEqual(link.sent[index].data, expected[index])
			link.emit(Data([UInt8(index + 1)]), on: rx)
		}
		try await awaitUART { replies.count == expected.count }
		XCTAssertEqual(replies, [Data([1]), Data([2]), Data([3]), Data([4])])
		XCTAssertEqual(link.sent.map(\.data), expected)
	}

	func testLaterInputReplacesOnlyItsOwnPendingZero() async {
		let queue = Fixture()
		let active = queue.submit(40, key: "motor")
		let zero = queue.submit(0, key: "motor")
		let dark = queue.submit(0, key: "lighting")
		let restart = queue.submit(65, key: "motor")
		XCTAssertEqual(queue.writes, [active])
		queue.reply()
		queue.reply()
		queue.reply()
		XCTAssertEqual(queue.writes, [active, restart, dark])
		queue.expect(zero, .replaced)
		await queue.verify()
	}

	func testBurstLongerThanCapacityKeepsOnlyLatestPerKey() async {
		let queue = Fixture()
		let active = queue.submit(1, key: "motor")
		var motor = queue.submit(2, key: "motor")
		var lights = queue.submit(3, key: "lighting")
		for index in 0..<(BLEUARTLane.capacity * 4) {
			queue.expect(motor, .replaced)
			queue.expect(lights, .replaced)
			motor = queue.submit(UInt8(index % 101), key: "motor")
			lights = queue.submit(UInt8(100 - index % 101), key: "lighting")
		}
		XCTAssertEqual(queue.writes, [active])
		queue.reply()
		queue.reply()
		queue.reply()
		XCTAssertEqual(queue.writes, [active, motor, lights])
		await queue.verify()
	}

	func testFullQueueAcceptsReplacementButRejectsNewKey() async {
		let queue = Fixture()
		let active = queue.submit(1)
		let old = queue.submit(2, key: "motor")
		let reads = (1..<BLEUARTLane.capacity).map { _ in queue.submit(3) }
		let rejected = queue.submit(4, key: "lighting")
		let latest = queue.submit(5, key: "motor")
		queue.expect(old, .replaced)
		queue.expect(rejected, .overloaded)
		for _ in 0..<(reads.count + 2) { queue.reply() }
		XCTAssertEqual(queue.writes, [active, latest] + reads)
		await queue.verify()
	}

	func testDetachLeavesOtherOwnersSameKeyIntact() async {
		let queue = Fixture()
		let active = queue.submit(1, key: "motor")
		let other = queue.submit(2, key: "motor", owner: UUID())
		let pending = queue.submit(3, key: "motor")
		queue.advance(.detach(queue.owner))
		queue.expect(active, .disconnected)
		queue.expect(pending, .disconnected)
		XCTAssertEqual(queue.writes, [active])
		queue.advance(.feedback(Data([99])))
		XCTAssertEqual(queue.writes, [active, other])
		queue.reply()
		await queue.verify()
	}

	func testTimeoutAndStaleCancellationCannotRemoveReplacement() async {
		let queue = Fixture()
		let active = queue.submit(1, key: "motor")
		let old = queue.submit(2, key: "motor")
		let latest = queue.submit(3, key: "motor")
		queue.advance(.cancel(old.id))
		queue.advance(.deadline(active.id))
		queue.expect(old, .replaced)
		queue.expect(active, .timedOut)
		queue.advance(.feedback(Data()))
		XCTAssertEqual(queue.writes, [active])
		queue.advance(.drained(active.id))
		queue.advance(.failed(active.id, .notSent(.unsupported)))
		XCTAssertEqual(queue.writes, [active, latest])
		queue.reply()
		await queue.verify()
	}

	func testCloseDuringCancellationDrainCompletesWaitingRequestsOnce() async {
		let queue = Fixture()
		let active = queue.submit(1)
		let pending = queue.submit(2, key: "motor")
		let read = queue.submit(3)
		queue.advance(.cancel(active.id))
		queue.expect(active, .cancelled)
		queue.expect(pending, .disconnected)
		queue.expect(read, .disconnected)
		queue.close()
		queue.advance(.drained(active.id))
		queue.advance(.feedback(Data([99])))
		XCTAssertEqual(queue.writes, [active])
		await queue.verify()
	}
}

/// Inject events synchronously. Close the result stream before collecting so a
/// missing completion fails the comparison instead of suspending the test.
@MainActor
private final class Fixture {
	let owner = UUID()
	private let input = AsyncStream<BLECentralInput>.makeStream()
	private let results = AsyncStream<BLEUARTResult>.makeStream()
	private let tx = BLEAddress(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx))
	private let lane: BLEUARTLane
	private(set) var writes: [BLEWrite] = []
	private var expected: [UUID: BLEUARTOutcome] = [:]

	init() {
		let session = BLESessionID(peripheral: UUID())
		let key = BLEUARTKey(session: session, feedback: BLEAddress(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)))
		lane = BLEUARTLane(key: key, input: input.continuation)
	}

	func submit(
		_ byte: UInt8,
		key: String? = nil,
		owner: UUID? = nil
	) -> BLEWrite {
		let write = BLEWrite(address: tx, payload: Data([byte]), mode: .withResponse)
		expect(write, .response(Data([42])))
		advance(.enqueue(BLEUARTRequest(
			owner: owner ?? self.owner,
			write: write,
			timeout: .seconds(60),
			dropKey: key,
			results: results.continuation,
			expectation: .feedback,
			submissionTimeout: nil
		)))
		return write
	}

	func expect(_ write: BLEWrite, _ outcome: BLEUARTOutcome) {
		expected[write.id] = outcome
	}

	func advance(_ action: BLEUARTAction) {
		if let write = lane.advance(action) { writes.append(write) }
	}

	func reply() { advance(.feedback(Data([42]))) }
	func close() { lane.close(.disconnected) }

	func verify() async {
		XCTAssertTrue(lane.idle)
		close()
		input.continuation.finish()
		results.continuation.finish()
		var actual: [UUID: BLEUARTOutcome] = [:]
		for await result in results.stream {
			XCTAssertNil(actual.updateValue(result.outcome, forKey: result.token))
		}
		XCTAssertEqual(actual, expected)
	}
}
