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
		XCTAssertEqual(device.name, "Tenka")
		device.updateNames(advertised: "Hello", peripheral: "Tenka")
		XCTAssertEqual(device.name, "Hello")
		XCTAssertEqual(device.peripheralName, "Tenka")
		XCTAssertNil(device.reportedName)
		device.name = "Train"
		XCTAssertEqual(device.name, "Train")
		device.name = ""
		XCTAssertEqual(device.name, "Hello")
	}

	func testRenameUsesBarePrefixAndCRLF() {
		XCTAssertEqual(CircuitCube.nameCommand("A"), Data([0x6E, 0x41, 0x0D, 0x0A]))
		XCTAssertEqual(CircuitCube.nameCommand("Train 7_A-b"), Data("nTrain 7_A-b\r\n".utf8))
	}

	func testTwentyBytesAcceptedWithoutTruncation() {
		let name = "12345678901234567890"
		XCTAssertEqual(CircuitCube.nameCommand(name), Data("n12345678901234567890\r\n".utf8))
		XCTAssertNil(CircuitCube.nameCommand(name + "A"))
	}

	func testRejectInvalidInputAnywhere() {
		for invalid in ["", "   ", "A=B", "A?B", "Café", "A\r\nB", "A\0B", "!A", "B!"] {
			XCTAssertNil(CircuitCube.nameCommand(invalid))
		}
	}

	func testReadNameAcceptsTextAndRejectsOtherReplies() {
		XCTAssertEqual(CircuitCube.decodedName(Data("Tenka1234".utf8)), "Tenka1234")
		XCTAssertEqual(CircuitCube.decodedName(Data("Train A\r\n".utf8)), "Train A")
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
