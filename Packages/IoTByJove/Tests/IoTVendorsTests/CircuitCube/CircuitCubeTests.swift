import XCTest
import CoreBluetooth
import IoTByJove
import IoTVendors

final class CircuitCubeTests: XCTestCase {
	@MainActor
	func testServiceAndUARTCharacteristicIdentifiers() {
		let service = CircuitCube.Service
		let tx = service.baseAddress.apply(channel: UARTChannel.tx)
		let rx = service.baseAddress.apply(channel: UARTChannel.rx)
		XCTAssertEqual(service.identifier, CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E"))
		XCTAssertEqual(service.characteristic(for: tx).identifier, CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E"))
		XCTAssertEqual(service.characteristic(for: rx).identifier, CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E"))
	}
}
