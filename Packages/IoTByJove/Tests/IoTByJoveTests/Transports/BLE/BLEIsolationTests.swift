import Foundation
import XCTest
import IoTByJove

@MainActor
final class BLEIsolationTests: XCTestCase {
	func testFailedConnectionAllowsRetryAndCancellation() {
		var attempts: [Bool] = []
		let device = BLEDevice(
			name: nil, deviceID: UUID(), service: BLEServiceIdentity(name: "Fixture"),
			makeConnection: { attempts.append($0) }
		)
		device.connect()
		device.connect()
		XCTAssertEqual(attempts, [true])
		device.updatePreviewConnection(.disconnected(ConnectionError(.connectionFailed, progress: .establishing)))
		XCTAssertEqual(device.connectionState, .disconnected(ConnectionError(.connectionFailed, progress: .establishing)))
		device.connect()
		device.disconnect()
		device.updatePreviewConnection(.disconnected(nil))
		XCTAssertEqual(attempts, [true, true, false])
		XCTAssertEqual(device.connectionState, .disconnected(nil))
	}

	func testResponseCanStartAnotherRequestExactlyOnce() async throws {
		let link = TestBroadcaster()
		let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		let uart = BLEUART(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx), rx, link)
		uart.connect()
		defer { uart.disconnect() }
		var replies: [Data?] = []
		uart.call(Data([1]), timeout: 1_000, response: { first in
			replies.append(first)
			uart.call(Data([2]), timeout: 1_000, response: { replies.append($0) })
		})
		try await awaitUART { link.sent.count == 1 }
		link.emit(Data([11]), on: rx)
		try await awaitUART { link.sent.count == 2 }
		XCTAssertEqual(link.sent.map(\.data), [Data([1]), Data([2])])
		link.emit(Data([12]), on: rx)
		try await awaitUART { replies.count == 2 }
		XCTAssertEqual(replies, [Data([11]), Data([12])])
	}

	func testTimeoutCanStartAnotherRequestExactlyOnce() async throws {
		let link = TestBroadcaster()
		let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		let uart = BLEUART(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx), rx, link)
		uart.connect()
		defer { uart.disconnect() }
		await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
			uart.call(Data([1]), timeout: 10, response: { reply in
				XCTAssertNil(reply)
				uart.call(Data([2]), timeout: 1_000, response: nil)
				done.resume()
			})
		}
		try await awaitUART { link.sent.count == 2 }
		XCTAssertEqual(link.sent.map(\.data), [Data([1]), Data([2])])
	}

	func testReplacementCompletionCanDisconnectWithoutRevivingTheQueue() async throws {
		let link = TestBroadcaster()
		let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		let uart = BLEUART(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx), rx, link)
		uart.connect()
		var cancelled: [Int] = []
		uart.call(Data([1]), timeout: 1_000, response: { _ in cancelled.append(1) })
		try await awaitUART { link.sent.count == 1 }
		uart.call(Data([2]), dropKey: "speed", response: { _ in
			cancelled.append(2)
			uart.disconnect()
		})
		uart.call(Data([3]), dropKey: "speed", response: { _ in cancelled.append(3) })
		try await awaitUART { cancelled.count == 3 }
		XCTAssertEqual(cancelled, [2, 1, 3])
		uart.connect()
		uart.call(Data([4]), response: nil)
		try await awaitUART { link.sent.count == 2 }
		XCTAssertEqual(link.sent.map(\.data), [Data([1]), Data([4])])
		uart.disconnect()
	}

	func testSilenceExpiresAndProducerCanBeReleasedWithPendingTask() async throws {
		let reader = BLERFIDProducer(
			device: NullBLECharacteristicAccess(),
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback,
			noiseThresholdMS: 3_000,
			silenceThresholdSecs: 0.02
		)
		reader.receive(.init(reader: 1, id: Data([1])))
		XCTAssertNotNil(reader.currentRFID)
		let deadline = ContinuousClock.now.advanced(by: .seconds(2))
		while reader.currentRFID != nil && ContinuousClock.now < deadline {
			try await Task.sleep(for: .milliseconds(10))
		}
		XCTAssertNil(reader.currentRFID)

		weak var released: BLERFIDProducer?
		do {
			let temporary = BLERFIDProducer(
				device: NullBLECharacteristicAccess(),
				component: EmptyComponent(0),
				category: EmptyCategory(0),
				subCategory: EmptySubCategory(0),
				channel: PropertyChannel.feedback,
				noiseThresholdMS: 3_000,
				silenceThresholdSecs: 60
			)
			released = temporary
			temporary.receive(.init(reader: 1, id: Data([2])))
			temporary.resetRFID()
			XCTAssertNil(temporary.currentRFID)
			temporary.receive(.init(reader: 1, id: Data([3])))
		}
		await Task.yield()
		XCTAssertNil(released)
	}
}
