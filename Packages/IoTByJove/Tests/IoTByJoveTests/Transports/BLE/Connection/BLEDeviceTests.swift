import XCTest
@testable import IoTByJove

@MainActor
final class BLEDeviceTests: XCTestCase {
	func testHardwareIndependentConnectionStateMachine() {
		var requests: [Bool] = []
		let device = BLEDevice(
			name: "Test",
			deviceID: UUID(),
			service: BLEServiceIdentity(name: "TestService"),
			makeConnection: { requests.append($0) }
		)

		XCTAssertEqual(device.connectionState, .disconnected(nil))
		device.connect()
		XCTAssertEqual(device.connectionState, .connecting(.initiating))
		XCTAssertEqual(requests, [true])

		device.updatePreviewConnection(.connected)
		XCTAssertEqual(device.connectionState, .connected)

		device.disconnect()
		XCTAssertEqual(requests, [true, false])
		device.updatePreviewConnection(.disconnected(nil))
		XCTAssertEqual(device.connectionState, .disconnected(nil))
	}

	func testSendWithoutHardwareReportsNotSent() {
		let device = BLEDevice(
			name: "Test",
			deviceID: UUID(),
			service: BLEServiceIdentity(name: "TestService"),
			makeConnection: { _ in }
		)
		var response: BLEWriteResult?

		device.send(
			data: Data([0x01]),
			to: DeviceAddress(),
			confirmed: { response = $0 }
		)

		guard case .notSent(.disconnected) = response else {
			return XCTFail("Expected .notSent when no peripheral/characteristic exists")
		}
	}

	func testNullAccessAlwaysCompletes() {
		let link: any BLECharacteristicAccess = NullBLECharacteristicAccess()
		XCTAssertEqual(link.request(value: DeviceAddress()), .disconnected)
		var calls = 0
		for mode in [BLEWriteMode.withResponse, .withoutResponse] {
			link.send(data: Data([1]), to: DeviceAddress(), mode: mode) { result in
				guard case .notSent(.disconnected) = result else { return XCTFail() }
				calls += 1
			}
		}
		XCTAssertEqual(calls, 2)
	}

	func testBackpressureKeepsLatestPerAddressUntilModeChanges() {
		var waiting = BLEWaitingWrites()
		let address = BLEAddress(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx))
		let other = BLEAddress(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx))
		let first = BLEWrite(address: address, payload: Data([1]), mode: .withoutResponse)
		let second = BLEWrite(address: address, payload: Data([2]), mode: .withoutResponse)
		let stop = BLEWrite(address: address, payload: Data([0]), mode: .withResponse)
		let independent = BLEWrite(address: other, payload: Data([3]), mode: .withoutResponse)
		XCTAssertNil(waiting.replace(with: first, blocked: true))
		XCTAssertNil(waiting.replace(with: independent, blocked: true))
		XCTAssertEqual(waiting.replace(with: second, blocked: true), first)
		XCTAssertFalse(waiting.discard(first))
		XCTAssertEqual(waiting.replace(with: stop, blocked: false), second)
		XCTAssertEqual(waiting.drain(), [independent])
		XCTAssertTrue(waiting.drain().isEmpty)
	}

	func testWriteCapabilitiesResolveBothPreferences() {
		let both: BLECharacteristicCapabilities = [.write, .writeWithoutResponse]
		for mode in [BLEWriteMode.withResponse, .withoutResponse] {
			XCTAssertEqual(both.writeMode(preferred: mode), mode)
			XCTAssertEqual(BLECharacteristicCapabilities.write.writeMode(preferred: mode), .withResponse)
			XCTAssertEqual(BLECharacteristicCapabilities.writeWithoutResponse.writeMode(preferred: mode), .withoutResponse)
			XCTAssertNil(BLECharacteristicCapabilities.read.writeMode(preferred: mode))
		}
	}

	func testPreviewNameAndIdentity() {
		let id = UUID()
		let device = BLEDevice(
			name: nil,
			deviceID: id,
			service: BLEServiceIdentity(name: "Fallback"),
			makeConnection: { _ in }
		)
		XCTAssertEqual(device.id, id)
		XCTAssertEqual(device.name, "Fallback")
	}
}

extension BLEDeviceTests {
	func testFailureCarriesDiagnosticsAndRetryReplacesIt() {
		let device = BLEDevice(preview: "Test")
		let error = NSError(domain: "fixture", code: 19, userInfo: [NSLocalizedDescriptionKey: "Original"])
		device.connect()
		device.updatePreviewConnection(.disconnected(BLEConnectionLifecycle.preparing(.establishing).failure(error, availability: nil)))
		guard case .disconnected(let failure?) = device.connectionState else {
			return XCTFail("Expected a connection failure")
		}
		XCTAssertEqual(failure.reason, .connectionFailed)
		XCTAssertEqual(failure.progress, .establishing)
		XCTAssertEqual(failure.domain, "fixture")
		XCTAssertEqual(failure.code, 19)
		XCTAssertEqual(failure.diagnostic, "Original")
		device.updatePreviewConnection(.disconnected(nil))
		XCTAssertEqual(device.connectionState, .disconnected(failure))
		device.connect()
		XCTAssertEqual(device.connectionState, .connecting(.initiating))
	}

	func testUnsolicitedLossWithoutErrorDiffersFromCancellation() {
		let device = BLEDevice(preview: "Test")
		device.connect()
		device.updatePreviewConnection(.connected)
		device.updatePreviewConnection(.disconnected(BLEConnectionLifecycle.ready.failure(nil, availability: nil)))
		XCTAssertEqual(device.connectionState, .disconnected(ConnectionError(.connectionLost)))
		device.connect()
		device.disconnect()
		device.updatePreviewConnection(.disconnected(ConnectionError(.connectionFailed)))
		XCTAssertEqual(device.connectionState, .disconnected(nil))
	}

	func testOriginalDiscoveryFailureSurvivesTeardown() {
		let original = ConnectionError(
			.discoveryFailed,
			progress: .configuring,
			underlying: NSError(domain: "fixture", code: 27)
		)
		let lifecycle = BLEConnectionLifecycle.failed(original)
		XCTAssertEqual(lifecycle.terminalFailure(nil, availability: nil, closing: true), original)
		XCTAssertNil(BLEConnectionLifecycle.ready.terminalFailure(nil, availability: nil, closing: true))
		XCTAssertEqual(lifecycle.failure(NSError(domain: "teardown", code: 1), availability: nil), original)
		XCTAssertEqual(BLEConnectionLifecycle.ready.failure(nil, availability: .unavailable).reason, .unavailable)
	}
}
