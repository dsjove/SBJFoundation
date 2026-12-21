import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLECentralTests: XCTestCase {
	private var service: BLEServiceID {
		BLEServiceID(BLEServiceIdentity(name: "Fixture"))
	}

	private var address: BLEAddress {
		BLEAddress(DeviceAddress(
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.control
		))
	}

	private func drain(_ inputs: [BLECentralInput]) async -> [BLECentralOutput] {
		let port = BLECentralPort(transport: nil)
		for input in inputs {
			XCTAssertTrue(port.submit(input))
		}
		port.finish()
		var result: [BLECentralOutput] = []
		for await output in port.outputs {
			result.append(output)
		}
		return result
	}

	func testPayloadLimitIncludesBoundaryAndRejectsOversize() {
		for mode in [BLEWriteMode.withResponse, .withoutResponse] {
			let write = BLEWrite(address: address, payload: Data(repeating: 1, count: 23), mode: mode)
			XCTAssertNil(write.sizeFailure(maximum: 23))
			XCTAssertEqual(write.sizeFailure(maximum: 20), .payloadTooLarge(actual: 23, maximum: 20))
		}
	}

	func testLateAcknowledgementCannotCompleteSuccessor() async {
		let id = BLESessionID(peripheral: UUID())
		let first = BLEWrite(address: address, payload: Data([1]), mode: .withResponse)
		let next = BLEWrite(address: address, payload: Data([2]), mode: .withResponse)
		let outputs = await drain([
			.command(.connect(id, service: service)), .event(.ready(id)),
			.command(.write(id, first)), .submitted(id, first.id, .withResponse),
			.expired(id, first.id), .command(.write(id, next)), .submitted(id, next.id, .withResponse),
			.event(.writeFinished(id, id: first.id, outcome: .responseReceived)),
			.event(.writeFinished(id, id: next.id, outcome: .responseReceived)),
			.expired(id, next.id), .event(.ended(id, failure: nil))
		])
		let completions = outputs.filter {
			if case .publish(.writeFinished) = $0 { return true }
			return false
		}
		XCTAssertEqual(completions, [
			.publish(.writeFinished(id, id: first.id, outcome: .timedOut)),
			.publish(.writeFinished(id, id: next.id, outcome: .responseReceived))
		])
	}

	func testBoundaryCopiesExactWireBytes() {
		let source = DeviceAddress(
			component: EmptyComponent(0x81),
			category: EmptyCategory(0x02),
			subCategory: EmptySubCategory(0xFE),
			channel: PropertyChannel.feedback
		)
		let expected = Data([0x81, 0x02, 0xFE, 0x02])
		let suffix = Data(0xA0...0xAB)
		let identity = BLEServiceIdentity(baseAddress: source, identifier: suffix, name: "Fixture")
		XCTAssertEqual(BLEAddress(source).bytes, expected)
		XCTAssertEqual(BLEServiceID(identity).bytes, expected + suffix)
	}

	func testStoppedScanCannotPublishIntoReplacement() async {
		let first = BLEScanID()
		let second = BLEScanID()
		let peripheral = UUID()
		let start = BLECommand.startScan(first, services: [service])
		let next = BLECommand.startScan(second, services: [service])
		let stale = BLEEvent.discovered(first, peripheral: peripheral, service: service, advertisedName: "Old")
		let other = BLEServiceID(BLEServiceIdentity(name: "Other"))
		let fresh = BLEEvent.discovered(second, peripheral: peripheral, service: service, advertisedName: "New")
		let outputs = await drain([
			.command(start), .command(.stopScan(first)), .command(next),
			.event(stale), .command(.stopScan(first)),
			.event(.discovered(second, peripheral: peripheral, service: other, advertisedName: "Ignored")),
			.event(fresh)
		])
		XCTAssertEqual(outputs, [
			.perform(start), .perform(.stopScan(first)), .perform(next),
			.rejected(.stopScan(first), .stale), .publish(fresh), .perform(.stopScan(second))
		])
	}

	func testScanPauseAndResumeLeaveConnectedSessionOperational() async {
		let first = BLEScanID()
		let second = BLEScanID()
		let session = BLESessionID(peripheral: UUID())
		let connect = BLECommand.connect(session, service: service)
		let start = BLECommand.startScan(first, services: [service])
		let resume = BLECommand.startScan(second, services: [service])
		let read = BLECommand.read(session, address)
		let value = BLEEvent.value(session, address, Data([7]))
		let discovery = BLEEvent.discovered(second, peripheral: UUID(), service: service, advertisedName: "Other")
		let outputs = await drain([
			.command(start), .command(connect), .event(.ready(session)),
			.command(.stopScan(first)), .command(read), .event(value),
			.command(resume), .event(discovery), .command(read),
			.command(.disconnect(session)), .event(.ended(session, failure: nil)),
			.command(.stopScan(second))
		])
		XCTAssertEqual(outputs, [
			.perform(start), .perform(connect), .publish(.ready(session)),
			.perform(.stopScan(first)), .perform(read), .publish(value),
			.perform(resume), .publish(discovery), .perform(read),
			.perform(.disconnect(session)), .publish(.ended(session, failure: nil)),
			.perform(.stopScan(second))
		])
	}

	func testInvalidationRejectsOldCommandsAndLateEventsUntilRediscovery() async {
		let id = BLESessionID(peripheral: UUID())
		let connect = BLECommand.connect(id, service: service)
		let write = BLEWrite(address: address, payload: Data([1]), mode: .withResponse)
		let change = BLEEvent.invalidated(id, [address])
		let read = BLECommand.read(id, address)
		let late = BLEEvent.writeFinished(id, id: write.id, outcome: .responseReceived)
		let outputs = await drain([
			.command(connect), .event(.ready(id)), .command(.write(id, write)),
			.event(change), .event(change), .event(.ready(id)), .event(late),
			.command(read), .command(.rediscover(id)), .command(.write(id, write)),
			.event(.value(id, address, Data([9]))), .event(.ready(id)), .event(late),
			.command(read), .event(.ended(id, failure: nil))
		])
		XCTAssertEqual(outputs, [
			.perform(connect), .publish(.ready(id)), .perform(.write(id, write)),
			.publish(change), .publish(.writeFinished(id, id: write.id, outcome: .notSent(.characteristicUnavailable))),
			.rejected(read, .notReady), .perform(.rediscover(id)), .rejected(.write(id, write), .notReady),
			.publish(.ready(id)), .perform(read), .publish(.ended(id, failure: nil))
		])
	}

	func testDisconnectWinsOverPendingRediscovery() async {
		let id = BLESessionID(peripheral: UUID())
		let connect = BLECommand.connect(id, service: service)
		let change = BLEEvent.invalidated(id, [address])
		let outputs = await drain([
			.command(connect), .event(.ready(id)), .event(change),
			.command(.disconnect(id)), .command(.rediscover(id)), .event(.ready(id)),
			.event(.ended(id, failure: nil))
		])
		XCTAssertEqual(outputs, [
			.perform(connect), .publish(.ready(id)), .publish(change), .perform(.disconnect(id)),
			.rejected(.rediscover(id), .notReady), .publish(.ended(id, failure: nil))
		])
	}

	func testEarlyWriteIsRejectedAndNeverReplayedOnReadiness() async {
		let session = BLESessionID(peripheral: UUID())
		let connect = BLECommand.connect(session, service: service)
		let write = BLECommand.write(session, BLEWrite(address: address, payload: Data([64]), mode: .withoutResponse))
		let outputs = await drain([
			.command(connect), .command(connect), .command(write), .event(.ready(session)),
			.event(.ready(session)), .command(.disconnect(session)), .command(write),
			.event(.ended(session, failure: nil))
		])
		XCTAssertEqual(outputs, [
			.perform(connect), .rejected(connect, .alreadyActive), .rejected(write, .notReady),
			.publish(.ready(session)), .perform(.disconnect(session)),
			.rejected(write, .notReady), .publish(.ended(session, failure: nil))
		])
	}

	func testLateEventsCannotAffectReconnectedPeripheral() async {
		let id = UUID()
		let old = BLESessionID(peripheral: id)
		let current = BLESessionID(peripheral: id)
		let first = BLECommand.connect(old, service: service)
		let second = BLECommand.connect(current, service: service)
		let failure = BLEEvent.ended(old, failure: ConnectionError(.connectionFailed, underlying: NSError(domain: "fixture", code: 5)))
		let value = BLEEvent.value(current, address, Data([9]))
		let outputs = await drain([
			.command(first), .event(failure), .command(second), .event(.ready(old)),
			.event(.ready(current)), .event(failure), .event(.value(old, address, Data([1]))),
			.command(.disconnect(old)), .event(value), .event(value), .event(.ended(current, failure: nil))
		])
		XCTAssertEqual(outputs, [
			.perform(first), .publish(failure), .perform(second), .publish(.ready(current)),
			.rejected(.disconnect(old), .stale), .publish(value), .publish(value),
			.publish(.ended(current, failure: nil))
		])
	}

	func testBurstPreservesSubmissionOrderIncludingFinalStop() async {
		let session = BLESessionID(peripheral: UUID())
		let writes = (Array(repeating: UInt8(64), count: 64) + [100, 0]).map {
			BLEWrite(address: address, payload: Data([$0]), mode: .withoutResponse)
		}
		var inputs: [BLECentralInput] = [
			.command(.connect(session, service: service)), .event(.ready(session))
		]
		for write in writes {
			inputs.append(.command(.write(session, write)))
		}
		let outputs = await drain(inputs)
		let sent = outputs.compactMap { output -> BLEWrite? in
			guard case .perform(.write(_, let write)) = output else { return nil }
			return write
		}
		XCTAssertEqual(sent, writes)
		let interrupted = outputs.compactMap { output -> UUID? in
			guard case .publish(.writeFinished(_, let id, .interrupted)) = output else { return nil }
			return id
		}
		XCTAssertEqual(interrupted, writes.map(\.id))
	}

	func testCompletionIsScopedToSessionAndDeliveredOnce() async {
		let a = BLESessionID(peripheral: UUID())
		let b = BLESessionID(peripheral: UUID())
		let first = BLECommand.connect(a, service: service)
		let second = BLECommand.connect(b, service: service)
		let write = BLEWrite(address: address, payload: Data([10]), mode: .withResponse)
		let request = BLECommand.write(a, write)
		let result = BLEEvent.writeFinished(a, id: write.id, outcome: .responseReceived)
		let outputs = await drain([
			.command(first), .command(second), .event(.ready(a)), .event(.ready(b)),
			.command(request), .command(request),
			.event(.writeFinished(b, id: write.id, outcome: .sentOnly)),
			.event(result), .event(result), .event(.ended(a, failure: nil)),
			.command(.read(b, address)), .event(.ended(b, failure: nil))
		])
		XCTAssertEqual(outputs, [
			.perform(first), .perform(second), .publish(.ready(a)), .publish(.ready(b)),
			.perform(request), .rejected(request, .duplicateWrite), .publish(result),
			.publish(.ended(a, failure: nil)), .perform(.read(b, address)), .publish(.ended(b, failure: nil))
		])
	}

	func testCloseDrainsAlreadySubmittedCommandsAndRejectsNewWork() async {
		let port = BLECentralPort(transport: nil)
		let session = BLESessionID(peripheral: UUID())
		let connect = BLECommand.connect(session, service: service)
		XCTAssertTrue(port.submit(.command(connect)))
		port.finish()
		port.finish()
		XCTAssertFalse(port.submit(.event(.ready(session))))
		var outputs: [BLECentralOutput] = []
		for await output in port.outputs { outputs.append(output) }
		XCTAssertEqual(outputs, [.perform(connect), .perform(.disconnect(session))])
	}
}

extension BLECentralTests {
	func testConcurrentProducersKeepTheirOwnOrder() async {
		let port = BLECentralPort(transport: nil)
		let a = BLESessionID(peripheral: UUID())
		let b = BLESessionID(peripheral: UUID())
		for session in [a, b] {
			XCTAssertTrue(port.submit(.command(.connect(session, service: service))))
			XCTAssertTrue(port.submit(.event(.ready(session))))
		}
		let target = address
		await withTaskGroup(of: Bool.self) { group in
			for session in [a, b] {
				group.addTask {
					for index in UInt8(0)..<32 {
						let value = BLEEvent.value(session, target, Data([index]))
						guard port.submit(.event(value)) else { return false }
					}
					return true
				}
			}
			for await accepted in group { XCTAssertTrue(accepted) }
		}
		port.finish()
		var values: [BLESessionID: [Data]] = [:]
		for await output in port.outputs {
			if case .publish(.value(let session, _, let data)) = output {
				values[session, default: []].append(data)
			}
		}
		let expected = (UInt8(0)..<32).map { Data([$0]) }
		XCTAssertEqual(values[a], expected)
		XCTAssertEqual(values[b], expected)
	}
}

extension BLECentralTests {
	func testProgressIsScopedToConnectingAttempt() async {
		let id = BLESessionID(peripheral: UUID())
		let other = BLESessionID(peripheral: id.peripheral)
		let start = BLECommand.connect(id, service: service)
		let progress = BLEEvent.progress(id, .discovering)
		let stop = BLECommand.disconnect(id)
		let result = await drain([
			.command(start), .event(.progress(other, .establishing)),
			.event(progress), .event(.ready(id)), .event(progress),
			.command(stop), .event(.progress(id, .configuring)), .event(.ended(id, failure: nil))
		])
		XCTAssertEqual(result, [
			.perform(start), .publish(progress), .publish(.ready(id)),
			.perform(stop), .publish(.ended(id, failure: nil))
		])
	}

	func testCancellationSuppressesEvenMatchingProgress() async {
		let id = BLESessionID(peripheral: UUID())
		let start = BLECommand.connect(id, service: service)
		let stop = BLECommand.disconnect(id)
		let result = await drain([
			.command(start), .command(stop), .event(.progress(id, .discovering)),
			.event(.ready(id)), .event(.ended(id, failure: nil))
		])
		XCTAssertEqual(result, [.perform(start), .perform(stop), .publish(.ended(id, failure: nil))])
	}
}

extension BLECentralTests {
	func testNameUpdatesAreScopedToTheCurrentConnection() async {
		let first = BLESessionID(peripheral: UUID())
		let next = BLESessionID(peripheral: first.peripheral)
		let outputs = await drain([
			.command(.connect(first, service: service)),
			.event(.nameChanged(first, "Connecting")),
			.command(.disconnect(first)),
			.event(.nameChanged(first, "Closing")),
			.event(.ended(first, failure: nil)),
			.command(.connect(next, service: service)),
			.event(.ready(next)),
			.event(.nameChanged(first, "Stale")),
			.event(.nameChanged(next, "Current"))
		])
		let names = outputs.compactMap { output -> String? in
			guard case .publish(.nameChanged(_, let value)) = output else { return nil }
			return value
		}
		XCTAssertEqual(names, ["Connecting", "Current"])
	}
}
