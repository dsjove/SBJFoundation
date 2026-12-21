import Foundation
import XCTest
import CoreBluetooth
import IoTByJove
import IoTVendors
import SBJLocalization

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
	@MainActor
	func testUARTDescriptionsUseTheActualServiceQualifiedAddresses() {
		let service = CircuitCube.Service
		let device = BLEDevice(name: nil, deviceID: UUID(), service: service) { _ in }
		let tx = service.characteristic(for: service.baseAddress.apply(channel: UARTChannel.tx))
		let rx = service.characteristic(for: service.baseAddress.apply(channel: UARTChannel.rx))
		let cube = CircuitCube(device: device, powerDelivery: .paced)
		XCTAssertEqual(cube.id, device.id)
		XCTAssertEqual(device.characteristicNomenclature(for: tx), CircuitCubeNomenclature.cubeUARTCommand)
		XCTAssertEqual(device.characteristicNomenclature(for: rx), CircuitCubeNomenclature.cubeUARTResponse)
		let custom = SBJNomenclature(title: "Application command name")
		device.registerCharacteristicNomenclature(custom, for: tx, replaceExisting: true)
		let reopened = CircuitCube(device: device, powerDelivery: .paced)
		XCTAssertEqual(reopened.id, device.id)
		XCTAssertEqual(device.characteristicNomenclature(for: tx), custom)
		XCTAssertTrue(device.discoveredCharacteristics.isEmpty)
	}

}
