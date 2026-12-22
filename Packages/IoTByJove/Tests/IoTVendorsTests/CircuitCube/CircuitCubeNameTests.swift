import Foundation
import XCTest
@testable import IoTByJove
@testable import IoTVendors

@MainActor
final class CircuitCubeNameTests: XCTestCase {
	func testAdvertisedCubeNameWinsUntilExplicitReadOrRename() {
		let device = BLEDevice(name: nil, deviceID: UUID(), service: CircuitCube.Service) { _ in }
		XCTAssertEqual(device.name, "Circuit Cube")
		device.updateNames(advertised: nil, peripheral: "Tenka")
		XCTAssertEqual(device.name, "Circuit Cube")
		XCTAssertNil(device.names.hardware)
		XCTAssertEqual(device.peripheralName, "Tenka")
		device.updateNames(advertised: "Hello", peripheral: "Tenka")
		XCTAssertEqual(device.name, "Hello")
		XCTAssertEqual(device.peripheralName, "Tenka")
		XCTAssertNil(device.reportedName)
		device.name = "Panel"
		XCTAssertEqual(device.name, "Panel")
		device.name = ""
		XCTAssertEqual(device.name, "Hello")
	}

	func testRenameUsesBarePrefixAndCRLF() {
		XCTAssertEqual(CircuitCube.nameCommand("A"), Data([0x6E, 0x41, 0x0D, 0x0A]))
		XCTAssertEqual(CircuitCube.nameCommand("Panel 7_A-b"), Data("nPanel 7_A-b\r\n".utf8))
	}

	func testMakeNameValidFiltersTrimsAndTruncates() {
		XCTAssertEqual(CircuitCube.makeNameValid("  Panel 7_A-b  "), "Panel 7_A-b")
		XCTAssertEqual(CircuitCube.makeNameValid("A=B?Café!\r\n"), "ABCaf")
		XCTAssertEqual(CircuitCube.makeNameValid("12345678901234567890A"), "12345678901234567890")
		XCTAssertEqual(CircuitCube.makeNameValid("1234567890123456789 A"), "1234567890123456789")
		for invalid in ["", "   ", "?!é", "\0\r\n"] {
			XCTAssertNil(CircuitCube.makeNameValid(invalid))
		}
	}

	func testReadNameAcceptsTextAndRejectsOtherReplies() {
		XCTAssertEqual(CircuitCube.decodedName(Data("Tenka1234".utf8)), "Tenka1234")
		XCTAssertEqual(CircuitCube.decodedName(Data("Panel A\r\n".utf8)), "Panel A")
		for reply in [Data(), Data([0]), Data([1]), Data([255]), Data("3.75".utf8)] {
			XCTAssertNil(CircuitCube.decodedName(reply))
		}
	}
}

extension CircuitCubeNameTests {
	func testAdvertisingTerminatorIsRemovedAtDeviceBoundary() {
		let device = BLEDevice(name: "Hello\r\n", deviceID: UUID(), service: CircuitCube.Service) { _ in }
		device.updateNames(advertised: nil, peripheral: "Tenka")
		XCTAssertEqual(device.name, "Hello")
		XCTAssertEqual(device.advertisedName, "Hello")
	}
}

extension CircuitCubeNameTests {
	func testVendorNameIsSharedAndRetainedAcrossAdapterInstances() async {
		let device = BLEDevice(name: "Advertised", deviceID: UUID(), service: CircuitCube.Service,
			hardwareName: "Hardware") { _ in }
		let first = CircuitCube(device: device, powerDelivery: .paced)
		device.names.setAPI(read: { "Vendor" })
		let read = await first.names.readAPIName()
		XCTAssertEqual(read, "Vendor")
		XCTAssertEqual(device.name, "Vendor")
		XCTAssertNil(device.reportedName)
		device.reportedName = "Layout label"
		let second = CircuitCube(device: device, powerDelivery: .paced)
		XCTAssertTrue(second.names === first.names)
		XCTAssertTrue(second.names === device.names)
		XCTAssertEqual(second.names.hardware, "Hardware")
		XCTAssertEqual(second.names.advertised, "Advertised")
		XCTAssertEqual(second.names.api, "Vendor")
		XCTAssertEqual(second.names.displayName, "Layout label")
		device.reportedName = nil
		XCTAssertEqual(second.names.displayName, "Vendor")
		XCTAssertEqual(device.name, "Vendor")
	}
}

/// A hardware-independent peripheral that exercises the real Cube adapter,
/// UART queue and shared DeviceNames callbacks rather than replacing them.
@MainActor
private final class CubeNamePeripheral: BLECharacteristicAccess {
	let peripheral: BLEDevice
	private var stored = "Original"
	private var pendingName: String?
	private var reply: (@MainActor (Data) -> Void)?
	private(set) var commands: [Data] = []
	var failRename = false
	var applyDespiteFailure = false
	var renameReply: Data? = Data([0])
	var appliesRename = true

	init() {
		peripheral = BLEDevice(name: "Advertised", deviceID: UUID(), service: CircuitCube.Service,
			hardwareName: "Circuit Cube", makeConnection: { _ in })
	}

	var names: DeviceNames { peripheral.names }
	func updatePreviewConnection(_ state: ConnectionState) { peripheral.updatePreviewConnection(state) }
	func request(value: DeviceAddress) -> BLEReadRequestResult { .disconnected }
	func cachedValue(for value: DeviceAddress) -> Data? { nil }

	func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with receive: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		reply = receive
		return DeviceSubscription { [weak self] in self?.reply = nil }
	}

	func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	) {
		commands.append(data)
		if failRename, data.first == 0x6e, data != Data("n?".utf8) {
			if applyDespiteFailure {
				stored = String(decoding: data.dropFirst().dropLast(2), as: UTF8.self)
			}
			confirmed?(.error(NSError(domain: "CubeNameFixture", code: 17)))
			return
		}
		confirmed?(.sentOnly)
		if data == Data("b".utf8) {
			reply?(Data("3.75".utf8))
		} else if data == Data("n?".utf8) {
			reply?(Data(stored.utf8))
			if let pendingName {
				stored = pendingName
				self.pendingName = nil
			}
		} else if let text = String(data: data, encoding: .ascii),
			text.hasPrefix("n"), text.hasSuffix("\r\n") {
			let name = String(decoding: data.dropFirst().dropLast(2), as: UTF8.self)
			guard CircuitCube.makeNameValid(name) == name else {
				reply?(Data([1]))
				return
			}
			if appliesRename { pendingName = name }
			if let renameReply { reply?(renameReply) }
		}
	}
}

extension CircuitCubeNameTests {
	func testSharedAPIEditorRouteWritesAndVerifiesCubeName() async {
		let device = CubeNamePeripheral()
		let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
		cube.connect()
		device.updatePreviewConnection(.connected)
		defer {
			cube.disconnect()
			device.updatePreviewConnection(.disconnected(nil))
		}

		let names = device.names
		XCTAssertTrue(names.canReadAPIName)
		XCTAssertTrue(names.canWriteAPIName)
		let initial = await names.readAPIName()
		XCTAssertEqual(initial, "Original")
		names.reported = "Label"
		let invalid = await names.writeAPIName("!é?")
		XCTAssertEqual(invalid, .invalidName)
		XCTAssertEqual(device.commands, [Data("n?".utf8)])
		let result = await names.writeAPIName("  New? Cube!  ")
		XCTAssertEqual(result, .verified("New Cube"))
		XCTAssertEqual(names.api, "New Cube")
		XCTAssertEqual(names.advertised, "Advertised")
		XCTAssertEqual(names.reported, "Label")
		XCTAssertEqual(names.displayName, "Label")
		XCTAssertEqual(device.commands, [
			Data("n?".utf8), Data("nNew Cube\r\n".utf8), Data("n?".utf8), Data("n?".utf8)
		])
		names.reported = nil
		XCTAssertEqual(names.displayName, "New Cube")
	}
}

extension CircuitCubeNameTests {
	func testRenameReadbackDoesNotInterleaveAutomaticReads() async throws {
		let device = CubeNamePeripheral()
		let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
		cube.connect()
		device.updatePreviewConnection(.connected)
		defer {
			cube.disconnect()
			device.updatePreviewConnection(.disconnected(nil))
		}
		let names = cube.names
		let rename = Task { await names.writeAPIName("GGGG") }
		// The first read returns the old name; the real adapter then waits
		// before verifying again. Request telemetry and a name refresh in that gap.
		for _ in 0..<200 {
			if device.commands.count >= 2 { break }
			try await Task.sleep(for: .milliseconds(5))
		}
		XCTAssertEqual(device.commands, [Data("nGGGG\r\n".utf8), Data("n?".utf8)])
		let battery = Task { await cube.battery() }
		let refresh = Task { await names.readAPIName() }
		let renamed = await rename.value
		let volts = await battery.value
		let read = await refresh.value
		XCTAssertEqual(renamed, .verified("GGGG"))
		XCTAssertEqual(try XCTUnwrap(volts), 3.75 / 4.2, accuracy: 0.0001)
		XCTAssertEqual(read, "GGGG")
		XCTAssertEqual(names.api, "GGGG")
		XCTAssertEqual(Array(device.commands.prefix(3)), [
			Data("nGGGG\r\n".utf8), Data("n?".utf8), Data("n?".utf8)
		])
		XCTAssertEqual(Set(device.commands.dropFirst(3)), Set([Data("b".utf8), Data("n?".utf8)]))
		XCTAssertEqual(device.commands.count, 5)
	}
}

extension CircuitCubeNameTests {
	func testEditorRoutePreservesWriteErrorUnlessReadbackVerifies() async {
		let device = CubeNamePeripheral()
		let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
		cube.connect()
		device.updatePreviewConnection(.connected)
		defer {
			cube.disconnect()
			device.updatePreviewConnection(.disconnected(nil))
		}
		device.failRename = true
		let initial = await cube.names.writeAPIName("New")
		guard case .unverified(let stored, let error) = initial else {
			XCTFail("Expected failed verification")
			return
		}
		XCTAssertEqual(stored, "Original")
		XCTAssertEqual(cube.names.api, "Original")
		XCTAssertTrue(error?.contains("CubeNameFixture") == true)
		XCTAssertTrue(error?.contains("17") == true)
		XCTAssertEqual(device.commands, [Data("nNew\r\n".utf8)] + Array(repeating: Data("n?".utf8), count: 4))

		device.applyDespiteFailure = true
		let verified = await cube.names.writeAPIName("New")
		XCTAssertEqual(verified, .verified("New"))
		XCTAssertEqual(cube.names.api, "New")
	}
}

extension CircuitCubeNameTests {
	func testRenameDoesNotRequireSingleByteAcknowledgement() async {
		for packet in [Data([0, 13, 10]), Data("0\r\n".utf8), Data("unexpected\r\n".utf8)] {
			let device = CubeNamePeripheral()
			device.renameReply = packet
			let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
			cube.connect()
			device.updatePreviewConnection(.connected)
			let result = await cube.names.writeAPIName("ddd")
			XCTAssertEqual(result, .verified("ddd"))
			XCTAssertEqual(cube.names.api, "ddd")
			XCTAssertEqual(device.commands, [
				Data([0x6E, 0x64, 0x64, 0x64, 0x0D, 0x0A]),
				Data([0x6E, 0x3F]), Data([0x6E, 0x3F])
			])
			cube.disconnect()
		}
	}

	func testSilentRenameDoesNotRepeatWriteAndRequiresActualReadback() async {
		let device = CubeNamePeripheral()
		device.renameReply = nil
		device.appliesRename = false
		let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
		cube.connect()
		device.updatePreviewConnection(.connected)
		defer { cube.disconnect() }
		let result = await cube.names.writeAPIName("ddd")
		guard case .unverified(let observed, let diagnostic) = result else { return XCTFail("Expected failed verification") }
		XCTAssertEqual(observed, "Original")
		XCTAssertNotNil(diagnostic)
		XCTAssertEqual(cube.names.api, "Original")
		XCTAssertEqual(device.commands, [Data("nddd\r\n".utf8)] + Array(repeating: Data("n?".utf8), count: 4))
	}

	func testSilentRenameCanStillBeVerifiedWithoutReissuingWrite() async {
		let device = CubeNamePeripheral()
		device.renameReply = nil
		let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
		cube.connect()
		device.updatePreviewConnection(.connected)
		defer { cube.disconnect() }
		let result = await cube.names.writeAPIName("ddd")
		XCTAssertEqual(result, .verified("ddd"))
		XCTAssertEqual(cube.names.api, "ddd")
		XCTAssertEqual(device.commands, [
			Data("nddd\r\n".utf8),
			Data("n?".utf8),
			Data("n?".utf8)
		])
	}

	func testFramedRejectionIsPreservedAndNoOptimisticNameIsPublished() async {
		let device = CubeNamePeripheral()
		device.renameReply = Data([1, 13, 10])
		device.appliesRename = false
		let cube = CircuitCube(device: device.peripheral, broadcaster: device, powerDelivery: .paced)
		cube.connect()
		device.updatePreviewConnection(.connected)
		defer { cube.disconnect() }
		let result = await cube.names.writeAPIName("ddd")
		guard case .unverified(let observed, let diagnostic) = result else { return XCTFail("Expected failed verification") }
		XCTAssertEqual(observed, "Original")
		XCTAssertNotNil(diagnostic)
		XCTAssertEqual(cube.names.displayName, "Original")
		XCTAssertEqual(device.commands.filter { $0 == Data("nddd\r\n".utf8) }.count, 1)
	}
}
