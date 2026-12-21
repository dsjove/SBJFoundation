import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLEUARTLaneTests: XCTestCase {
	private let tx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx)
	private let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)

	private func request(
		_ value: UInt8,
		owner: UUID,
		results: AsyncStream<BLEUARTResult>.Continuation,
		expectation: BLEUARTExpectation = .feedback,
		submissionTimeout: Duration? = nil
	) -> BLEUARTRequest {
		BLEUARTRequest(
			owner: owner,
			write: BLEWrite(address: BLEAddress(tx), payload: Data([value]), mode: .withResponse),
			timeout: .seconds(60),
			dropKey: nil,
			results: results,
			expectation: expectation,
			submissionTimeout: submissionTimeout
		)
	}

	func testDeadlineAndDelayedResponseCannotCompleteSuccessorDuringDrain() async {
		let input = AsyncStream<BLECentralInput>.makeStream()
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let session = BLESessionID(peripheral: UUID())
		let key = BLEUARTKey(session: session, feedback: BLEAddress(rx))
		let lane = BLEUARTLane(key: key, input: input.continuation)
		let owner = UUID()
		let a = request(1, owner: owner, results: replies.continuation)
		let b = request(2, owner: owner, results: replies.continuation)
		XCTAssertEqual(lane.advance(.enqueue(a)), a.write)
		XCTAssertNil(lane.advance(.enqueue(b)))
		XCTAssertNil(lane.advance(.deadline(a.write.id)))
		XCTAssertEqual(lane.advance(.feedback(Data([11]))), b.write)
		XCTAssertNil(lane.advance(.deadline(a.write.id)))
		XCTAssertNil(lane.advance(.drained(a.write.id)))
		XCTAssertNil(lane.advance(.failed(a.write.id, .notSent(.unsupported))))
		XCTAssertNil(lane.advance(.feedback(Data([22]))))
		XCTAssertTrue(lane.idle)
		replies.continuation.finish()
		var results: [BLEUARTOutcome] = []
		for await result in replies.stream { results.append(result.outcome) }
		XCTAssertEqual(results, [.timedOut, .response(Data([22]))])
	}

	func testSeparateSubmissionAndResponseDeadlines() async {
		let input = AsyncStream<BLECentralInput>.makeStream()
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let key = BLEUARTKey(session: BLESessionID(peripheral: UUID()), feedback: BLEAddress(rx))
		let lane = BLEUARTLane(key: key, input: input.continuation)
		let owner = UUID()
		let first = request(1, owner: owner, results: replies.continuation, submissionTimeout: .seconds(60))
		let second = request(2, owner: owner, results: replies.continuation, submissionTimeout: .seconds(60))
		XCTAssertEqual(lane.advance(.enqueue(first)), first.write)
		XCTAssertNil(lane.advance(.enqueue(second)))
		lane.markSubmitted(first.write.id)
		// A previously queued submission deadline cannot end an admitted write.
		XCTAssertNil(lane.advance(.submissionDeadline(first.write.id)))
		XCTAssertEqual(lane.advance(.feedback(Data([0]))), second.write)
		// This successor never reaches CoreBluetooth.
		XCTAssertNil(lane.advance(.submissionDeadline(second.write.id)))
		XCTAssertNil(lane.advance(.drained(second.write.id)))
		XCTAssertTrue(lane.idle)
		lane.close(.disconnected)
		replies.continuation.finish()
		var outcomes: [BLEUARTOutcome] = []
		for await result in replies.stream { outcomes.append(result.outcome) }
		XCTAssertEqual(outcomes, [.response(Data([0])), .writeFailed(.submissionTimedOut)])
	}

	func testCancellationAndAdmissionLimitPreserveFIFO() async {
		let input = AsyncStream<BLECentralInput>.makeStream()
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let session = BLESessionID(peripheral: UUID())
		let key = BLEUARTKey(session: session, feedback: BLEAddress(rx))
		let lane = BLEUARTLane(key: key, input: input.continuation)
		let owner = UUID()
		let requests = (0..<(BLEUARTLane.capacity + 2)).map {
			request(UInt8($0), owner: owner, results: replies.continuation)
		}
		for request in requests { _ = lane.advance(.enqueue(request)) }
		XCTAssertNil(lane.advance(.cancel(requests[1].write.id)))
		XCTAssertNil(lane.advance(.cancel(requests[0].write.id)))
		XCTAssertEqual(lane.advance(.drained(requests[0].write.id)), requests[2].write)
		XCTAssertEqual(lane.advance(.failed(requests[2].write.id, .notSent(.unsupported))), requests[3].write)
		lane.close(.disconnected)
		replies.continuation.finish()
		var results: [UUID: BLEUARTOutcome] = [:]
		for await result in replies.stream {
			XCTAssertNil(results.updateValue(result.outcome, forKey: result.token))
		}
		XCTAssertEqual(results.count, requests.count)
		XCTAssertEqual(results[requests[0].write.id], .cancelled)
		XCTAssertEqual(results[requests[1].write.id], .cancelled)
		XCTAssertEqual(results[requests[2].write.id], .writeFailed(.notSent(.unsupported)))
		XCTAssertEqual(results[requests[3].write.id], .disconnected)
		XCTAssertEqual(results[requests[BLEUARTLane.capacity + 1].write.id], .overloaded)
	}

	func testTwoSessionsAdvanceIndependentlyAndAckIsNotFeedback() async {
		let port = BLECentralPort(transport: nil)
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let service = BLEServiceID(BLEServiceIdentity(name: "Fixture"))
		let a = BLEUARTKey(session: BLESessionID(peripheral: UUID()), feedback: BLEAddress(rx))
		let b = BLEUARTKey(session: BLESessionID(peripheral: UUID()), feedback: BLEAddress(rx))
		for key in [a, b] {
			_ = port.submit(.command(.connect(key.session, service: service)))
			_ = port.submit(.event(.ready(key.session)))
		}
		let first = request(1, owner: UUID(), results: replies.continuation)
		let waiting = request(2, owner: UUID(), results: replies.continuation)
		let other = request(3, owner: UUID(), results: replies.continuation)
		_ = port.submit(.uart(a, .enqueue(first)))
		_ = port.submit(.uart(a, .enqueue(waiting)))
		_ = port.submit(.event(.writeFinished(a.session, id: first.write.id, outcome: .responseReceived)))
		_ = port.submit(.uart(b, .enqueue(other)))
		_ = port.submit(.event(.value(b.session, b.feedback, Data([99]))))
		_ = port.submit(.submitted(b.session, other.write.id, .withResponse))
		_ = port.submit(.event(.value(b.session, b.feedback, Data([33]))))
		_ = port.submit(.event(.ended(a.session, failure: nil)))
		port.finish()
		var writes: [BLEWrite] = []
		for await output in port.outputs {
			if case .perform(.write(_, let write)) = output { writes.append(write) }
		}
		XCTAssertEqual(writes, [first.write, other.write])
		replies.continuation.finish()
		var outcomes: [BLEUARTOutcome] = []
		for await result in replies.stream { outcomes.append(result.outcome) }
		XCTAssertEqual(outcomes, [.response(Data([33])), .disconnected, .disconnected])
	}

	func testFeedbackWaitsForActivationAndSubmissionButNotAcknowledgement() async {
		let port = BLECentralPort(transport: nil)
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let session = BLESessionID(peripheral: UUID())
		let key = BLEUARTKey(session: session, feedback: BLEAddress(rx))
		let first = request(1, owner: UUID(), results: replies.continuation)
		let service = BLEServiceID(BLEServiceIdentity(name: "Fixture"))
		let inputs: [BLECentralInput] = [
			.command(.connect(session, service: service)), .event(.ready(session)),
			.command(.notifications(session, key.feedback, .never)),
			.uart(key, .enqueue(first)),
			.event(.value(session, key.feedback, Data([1]))),
			.event(.notificationState(session, key.feedback, .active)),
			.event(.value(session, key.feedback, Data([2]))),
			.submitted(session, first.write.id, .withResponse),
			.event(.value(session, key.feedback, Data([3]))),
			.event(.writeFinished(session, id: first.write.id, outcome: .responseReceived))
		]
		for input in inputs { XCTAssertTrue(port.submit(input)) }
		port.finish()
		var order: [String] = []
		for await output in port.outputs {
			switch output {
			case .perform(.write): order.append("write")
			case .publish(.value(_, _, let data)): order.append(String(data[0]))
			default: break
			}
		}
		XCTAssertEqual(order, ["1", "write", "2", "3"])
		replies.continuation.finish()
		var outcomes: [BLEUARTOutcome] = []
		for await result in replies.stream { outcomes.append(result.outcome) }
		XCTAssertEqual(outcomes, [.response(Data([3]))])
	}

	func testUARTKeepsFailureDetailsAfterAdmission() async {
		let port = BLECentralPort(transport: nil)
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let session = BLESessionID(peripheral: UUID())
		let key = BLEUARTKey(session: session, feedback: BLEAddress(rx))
		let service = BLEServiceID(BLEServiceIdentity(name: "Fixture"))
		let a = request(1, owner: UUID(), results: replies.continuation)
		let b = request(2, owner: UUID(), results: replies.continuation)
		let c = request(3, owner: UUID(), results: replies.continuation)
		let size = BLEWriteResult.NotSentReason.payloadTooLarge(actual: 23, maximum: 20)
		let failure = BLEFailure(domain: "fixture", code: 9)
		let inputs: [BLECentralInput] = [
			.command(.connect(session, service: service)), .event(.ready(session)),
			.uart(key, .enqueue(a)), .uart(key, .enqueue(b)), .uart(key, .enqueue(c)),
			.event(.writeFinished(session, id: a.write.id, outcome: .notSent(size))),
			.submitted(session, b.write.id, .withResponse),
			.event(.writeFinished(session, id: b.write.id, outcome: .failure(failure))),
			.submitted(session, c.write.id, .withoutResponse),
			.event(.writeFinished(session, id: c.write.id, outcome: .sentOnly)),
			.event(.valueFailed(session, key.feedback, .missingValue))
		]
		for input in inputs { XCTAssertTrue(port.submit(input)) }
		port.finish()
		for await _ in port.outputs {}
		replies.continuation.finish()
		var outcomes: [BLEUARTOutcome] = []
		for await result in replies.stream { outcomes.append(result.outcome) }
		XCTAssertEqual(outcomes, [
			.writeFailed(.notSent(size)), .writeFailed(.transport(domain: "fixture", code: 9)),
			.writeFailed(.value(.missingValue))
		])
	}

	func testFailedActivationStillAllowsWriteOnly() async {
		let input = AsyncStream<BLECentralInput>.makeStream()
		let replies = AsyncStream<BLEUARTResult>.makeStream()
		let key = BLEUARTKey(session: BLESessionID(peripheral: UUID()), feedback: BLEAddress(rx))
		let lane = BLEUARTLane(key: key, input: input.continuation)
		let first = request(1, owner: UUID(), results: replies.continuation)
		let next = request(2, owner: UUID(), results: replies.continuation, expectation: .writeOnly)
		lane.notification = .enabling
		XCTAssertNil(lane.advance(.enqueue(first)))
		XCTAssertNil(lane.advance(.enqueue(next)))
		XCTAssertEqual(lane.advance(.activation(.failed(.unsupported))), next.write)
		XCTAssertNil(lane.advance(.sent(next.write.id)))
		replies.continuation.finish()
		var outcomes: [BLEUARTOutcome] = []
		for await result in replies.stream { outcomes.append(result.outcome) }
		XCTAssertEqual(outcomes, [.writeFailed(.notification(.unsupported)), .sent])
	}

	func testCancelledAsyncCallDrainsLateFeedback() async throws {
		let link = TestBroadcaster()
		let uart = BLEUART(tx, rx, link)
		uart.connect()
		defer { uart.disconnect() }
		let task = Task<Data?, Never> { @MainActor in
			await uart.call(Data([1]), timeout: 2_000) { $0 }
		}
		try await awaitUART { link.sent.count == 1 }
		task.cancel()
		let result = await task.value
		XCTAssertNil(result)
		link.emit(Data([11]), on: rx)
		let next = Task<Data?, Never> { @MainActor in
			await uart.call(Data([2]), timeout: 2_000) { $0 }
		}
		try await awaitUART { link.sent.count == 2 }
		link.emit(Data([22]), on: rx)
		let value = await next.value
		XCTAssertEqual(value, Data([22]))
	}
}
