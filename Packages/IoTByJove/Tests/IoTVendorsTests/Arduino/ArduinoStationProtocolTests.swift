import Foundation
import XCTest
import IoTByJove
@testable import IoTVendors

@MainActor
final class ArduinoStationProtocolTests: XCTestCase {
	func testRegistrationWireVectorsMatchFirmware() throws {
		let tag = Data([0xc0, 5, 0x1f, 0x3b])
		var frame = ArduinoR4Matrix()
		frame[0, 0] = true
		frame[7, 11] = true
		let entry = ArduinoRFIDRegistration(tag: tag, logo: frame)
		let packets = try ArduinoRFIDRegistryProtocol.packets([entry], token: 0x12345678)
		XCTAssertEqual(packets, [
			Data([0, 0x78, 0x56, 0x34, 0x12, 1]),
			Data([1, 0, 4, 0xc0, 5, 0x1f, 0x3b]),
			Data([2, 0, 0, 0, 0, 0x80, 0, 0, 0, 0, 1, 0, 0, 0]),
			Data([3, 0x78, 0x56, 0x34, 0x12])
		])
		XCTAssertEqual(try ArduinoRFIDRegistryProtocol.packets([entry], token: 0x12345678, idleLogo: frame),
			Array(packets.dropLast()) + [Data([4, 0, 0, 0, 0x80, 0, 0, 0, 0, 1, 0, 0, 0]), packets[3]])
		XCTAssertEqual(ArduinoRFIDRegistryProtocol.command.pack(), Data([1, 0, 1, 1]))
		XCTAssertEqual(ArduinoRFIDRegistryProtocol.status.pack(), Data([1, 0, 1, 2]))
		XCTAssertEqual(try ArduinoRFIDRegistryProtocol.packets([], token: 1),
			[Data([0, 1, 0, 0, 0, 0]), Data([3, 1, 0, 0, 0])])
		XCTAssertThrowsError(try ArduinoRFIDRegistryProtocol.packets([entry, entry], token: 1))
		XCTAssertThrowsError(try ArduinoRFIDRegistryProtocol.packets([.init(tag: Data([1]), logo: frame)], token: 1))
		XCTAssertThrowsError(try ArduinoRFIDRegistryProtocol.packets(Array(repeating: entry, count: 33), token: 1))
		let long = ArduinoRFIDRegistration(tag: Data(repeating: 5, count: 10), logo: frame)
		XCTAssertTrue(try ArduinoRFIDRegistryProtocol.packets([long], token: 1).allSatisfy { $0.count <= 20 })
	}

	func testArduinoReaderOwnsTimeoutFeedbackAndExpiry() throws {
		let device = StationTestDevice()
		let reader = ArduinoRFIDReader(device: device, reader: 2)
		let detection = ArduinoRFIDReader.detectionAddress(reader: 2)
		let timeout = ArduinoRFIDReader.timeoutAddress(reader: 2)
		XCTAssertEqual(detection.pack(), Data([1, 0, 2, 2]))
		XCTAssertEqual(timeout.pack(), Data([1, 1, 2, 0]))
		XCTAssertEqual(ArduinoRFIDReader.timeoutAddress().pack(), Data([1, 1, 0, 0]))
		XCTAssertEqual(ArduinoRFIDReader.defaultTimeoutSeconds, 60)
		XCTAssertEqual(reader.observations.silenceThresholdSecs, 0)
		XCTAssertNil(reader.timeout.reported)
		XCTAssertTrue(device.sent.isEmpty) // no setup write or app-imposed timeout
		device.emit(UInt32(180).pack(), on: timeout) // existing persisted setting overrides default
		XCTAssertEqual(reader.timeout.reported, 180)
		var sightings: [SampledRFIDDetection] = []
		_ = reader.observations.subscribe { sightings.append($0) }
		let event = RFIDDetection(reader: 2, timeStampMS: 12, id: Data([1, 2, 3, 4]))
		device.emit(event.pack(), on: detection)
		XCTAssertEqual(reader.observations.currentRFID?.rfid, event)

		var rejected = false
		reader.requestTimeout(ArduinoRFIDReader.maximumTimeoutSeconds + 1) {
			if case .notSent(.rejected) = $0 { rejected = true }
		}
		XCTAssertTrue(rejected)
		reader.requestTimeout(30, allowed: { false }) { _ in }
		XCTAssertTrue(device.sent.isEmpty)
		reader.requestTimeout(0) { _ in }
		XCTAssertEqual(device.sent.count, 1)
		XCTAssertEqual(device.sent.first?.address, timeout)
		XCTAssertEqual(device.sent.first?.data, Data([0, 0, 0, 0]))
		XCTAssertEqual(device.sent.first?.mode, .withResponse)
		device.finishNext()
		XCTAssertEqual(reader.timeout.reported, 180) // transport ACK is not feedback
		device.emit(UInt32(0).pack(), on: timeout)
		XCTAssertEqual(reader.timeout.reported, 0)
		XCTAssertNotNil(reader.observations.currentRFID) // setting alone isn't a detection

		let cleared = Data([2, 0, 0, 0, 0x80, 0x3e, 0, 0, 0])
		device.emit(cleared, on: detection)
		XCTAssertNil(reader.observations.currentRFID)
		XCTAssertEqual(sightings.map(\.rfid), [event]) // expiry is not a new sighting
		device.emit(event.pack(), on: detection)
		XCTAssertEqual(reader.observations.currentRFID?.count, 1)
		reader.resetFeedback()
		XCTAssertNil(reader.observations.currentRFID)
		XCTAssertNil(reader.timeout.reported)
		device.emit(UInt32(5).pack(), on: timeout)
		XCTAssertEqual(reader.timeout.reported, 5)
		reader.invalidate()
		device.emit(event.pack(), on: detection)
		device.emit(UInt32(10).pack(), on: timeout)
		XCTAssertNil(reader.observations.currentRFID)
		XCTAssertNil(reader.timeout.reported)
	}

	func testLiveDrawingKeepsOnlyLatestWaitingFrame() async throws {
		let device = StationTestDevice()
		let display = ArduinoDisplay(device: device)
		let blank = ArduinoR4Matrix()
		var middle = blank
		middle[0, 0] = true
		var last = middle
		last[0, 1] = true
		var replaced = false
		display.requestLive(blank)
		display.requestLive(middle, completion: {
			if case .notSent(.replaced) = $0 { replaced = true }
		})
		display.requestLive(last)
		XCTAssertTrue(replaced)
		XCTAssertEqual(device.sent.count, 1)
		XCTAssertEqual(device.sent[0].address.pack(), Data([7, 2, 1, 1]))
		XCTAssertEqual(device.sent[0].mode, .withResponse)
		XCTAssertNil(display.feedback)
		device.finishNext()
		for _ in 0..<50 where device.sent.count < 2 {
			try await Task.sleep(for: .milliseconds(20))
		}
		XCTAssertEqual(device.sent.map(\.data), [blank.pack(), last.pack()])
		display.invalidate()
		device.finishNext()
		display.requestLive(blank)
		XCTAssertEqual(device.sent.count, 2)
	}

	func testRegistryStorageFailureAndExplicitRepublish() async throws {
		let device = StationTestDevice()
		let registry = ArduinoRFIDRegistry(device: device)
		let entry = ArduinoRFIDRegistration(tag: Data([0xc0, 5, 0x1f, 0x3b]), logo: ArduinoR4Matrix())
		registry.replace(with: [entry])
		registry.setReady(true)
		// Same four packets on each attempt: begin, tag, logo, commit.
		for attempt in 0..<2 {
			for index in 0..<4 {
				let count = attempt * 4 + index + 1
				for _ in 0..<50 where device.sent.count < count {
					try await Task.sleep(for: .milliseconds(10))
				}
				guard device.sent.count == count else { XCTFail("Registry packet not sent"); return }
				if index == 3 {
					var result = Data(device.sent[count - 1].data.dropFirst())
					result.append(attempt == 0 ? 3 : 1)
					device.emit(result, on: ArduinoRFIDRegistryProtocol.status)
				}
				device.finishNext()
			}
			for _ in 0..<50 where registry.status == .synchronizing { try await Task.sleep(for: .milliseconds(20)) }
			if attempt == 0 {
				XCTAssertEqual(registry.status, .storageError)
				XCTAssertNil(registry.confirmedTagCount)
				XCTAssertTrue(registry.detail?.contains("persistent storage failed") == true)
				registry.retry()
			} else {
				XCTAssertEqual(registry.status, .saved)
				XCTAssertEqual(registry.confirmedTagCount, 1)
				XCTAssertNil(registry.detail)
			}
		}
		registry.invalidate()
	}

	func testRegistrationWaitsForReadinessAndFirmwareStatus() async throws {
		let device = StationTestDevice()
		let registry = ArduinoRFIDRegistry(device: device)
		registry.replace(with: [])
		XCTAssertTrue(device.sent.isEmpty)
		registry.setReady(true)
		for _ in 0..<50 where device.sent.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
		XCTAssertEqual(device.sent.count, 1)
		device.finishNext()
		for _ in 0..<50 where device.sent.count < 2 { try await Task.sleep(for: .milliseconds(10)) }
		guard device.sent.count == 2 else { XCTFail("Commit not sent"); return }
		XCTAssertEqual(registry.status, .synchronizing)
		XCTAssertNil(registry.confirmedTagCount)
		var saved = Data(device.sent[1].data.dropFirst())
		saved.append(1)
		device.emit(saved, on: ArduinoRFIDRegistryProtocol.status)
		device.finishNext()
		for _ in 0..<50 where registry.status == .synchronizing { try await Task.sleep(for: .milliseconds(20)) }
		XCTAssertEqual(registry.status, .saved)
		XCTAssertEqual(registry.confirmedTagCount, 0)
		registry.replace(with: [])
		XCTAssertEqual(device.sent.count, 2)
		// The station's idle image is part of equality, even with zero tags.
		var diamond = ArduinoR4Matrix()
		diamond[1, 1] = true
		registry.replace(with: [], idleLogo: diamond)
		for _ in 0..<50 where device.sent.count < 3 { try await Task.sleep(for: .milliseconds(10)) }
		guard device.sent.count == 3 else { XCTFail("Idle-only update not sent"); return }
		device.finishNext()
		for _ in 0..<50 where device.sent.count < 4 { try await Task.sleep(for: .milliseconds(10)) }
		guard device.sent.count == 4 else { XCTFail("Idle logo not sent"); return }
		XCTAssertEqual(device.sent[3].data, Data([4]) + diamond.pack())
		device.finishNext()
		for _ in 0..<50 where device.sent.count < 5 { try await Task.sleep(for: .milliseconds(10)) }
		guard device.sent.count == 5 else { XCTFail("Idle commit not sent"); return }
		var idleSaved = Data(device.sent[4].data.dropFirst())
		idleSaved.append(1)
		device.emit(idleSaved, on: ArduinoRFIDRegistryProtocol.status)
		device.finishNext()
		for _ in 0..<50 where registry.status == .synchronizing { try await Task.sleep(for: .milliseconds(20)) }
		XCTAssertEqual(registry.status, .saved)
		registry.replace(with: [], idleLogo: diamond)
		XCTAssertEqual(device.sent.count, 5)
		registry.invalidate()
		XCTAssertEqual(registry.status, .disconnected)
		XCTAssertNil(registry.confirmedTagCount)
	}
}

@MainActor
private final class StationTestDevice: BLECharacteristicAccess {
	struct Write {
		let address: DeviceAddress
		let data: Data
		let mode: BLEWriteMode
	}
	var sent: [Write] = []
	private var completions: [@MainActor (BLEWriteResult) -> Void] = []
	private var sinks: [UUID: (DeviceAddress, @MainActor (Data) -> Void)] = [:]

	func canWrite(_ address: DeviceAddress?) -> Bool { address != nil }
	func send(data: Data, to value: DeviceAddress, mode: BLEWriteMode, confirmed: (@MainActor (BLEWriteResult) -> Void)?) {
		sent.append(.init(address: value, data: data, mode: mode))
		if let confirmed { completions.append(confirmed) }
	}
	func finishNext() { if !completions.isEmpty { completions.removeFirst()(.responseReceived) } }
	func request(value: DeviceAddress) -> BLEReadRequestResult { .queued }
	func cachedValue(for value: DeviceAddress) -> Data? { nil }
	func sink(id: UUID, to characteristic: DeviceAddress, with receive: @escaping @MainActor (Data) -> Void) -> DeviceSubscription {
		sinks[id] = (characteristic, receive)
		return .init { [weak self] in self?.sinks[id] = nil }
	}
	func emit(_ data: Data, on address: DeviceAddress) {
		for (observed, receive) in sinks.values where observed == address { receive(data) }
	}
}
