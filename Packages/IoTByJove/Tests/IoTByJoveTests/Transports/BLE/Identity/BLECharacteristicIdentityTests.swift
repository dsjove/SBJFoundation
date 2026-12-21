import CoreBluetooth
import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLECharacteristicIdentityTests: XCTestCase {
	func testCombinedNamePreservesDeployedBytes() {
		let service = BLEServiceIdentity(name: "Control Panel")
		XCTAssertEqual(service.identifier.data, Data([0, 0, 0, 0]) + Data("Control Pane".utf8))
		let short = BLEServiceIdentity(name: "Unit")
		XCTAssertEqual(short.identifier.data, Data([0, 0, 0, 0]) + Data("Unit".utf8) + Data(repeating: 0, count: 8))
		let relabeled = BLEServiceIdentity(identifier: service.identifier, name: "Panel")
		XCTAssertEqual(Set([service, relabeled]).count, 1)
		XCTAssertEqual(BLEServiceID(service), BLEServiceID(relabeled))
	}

	func testRenamedComposedServicePreservesWireIdentityAndReadiness() {
		let namespace = Data([0x54, 0x72, 0x61, 0x69, 0x6E, 0x20, 0x53, 0x74, 0x61, 0x74, 0x69, 0x6F])
		let deployed = BLEServiceIdentity(name: String(decoding: namespace + Data([0x6E]), as: UTF8.self))
		let docking = BLEServiceIdentity(
			baseAddress: DeviceAddress(),
			identifier: namespace,
			name: "Docking Station"
		)
		XCTAssertEqual(docking, deployed)
		XCTAssertEqual(BLEServiceID(docking), BLEServiceID(deployed))
		XCTAssertTrue(BLEServiceID(docking).composed)
		for address in [
			DeviceAddress(
				component: EmptyComponent(1),
				category: EmptyCategory(0),
				subCategory: EmptySubCategory(0),
				channel: PropertyChannel.feedback
			),
			DeviceAddress(
				component: EmptyComponent(1),
				category: EmptyCategory(2),
				subCategory: EmptySubCategory(0),
				channel: PropertyChannel.feedback
			),
			DeviceAddress(
				component: EmptyComponent(7),
				category: EmptyCategory(2),
				subCategory: EmptySubCategory(0),
				channel: PropertyChannel.property
			)
		] {
			XCTAssertEqual(docking.characteristic(for: address), deployed.characteristic(for: address))
		}
	}

	func testShortAndExpandedIdentifiersShareWireIdentity() throws {
		let service = try XCTUnwrap(BLEServiceIdentity(identifier: "180F", name: "Battery"))
		let expanded = try XCTUnwrap(BLEServiceIdentity(identifier: "0000180F-0000-1000-8000-00805F9B34FB", name: "Batterie"))
		let wide = try XCTUnwrap(BLEServiceIdentity(identifier: "0000180f", name: "Power"))
		XCTAssertEqual(Set([service, wide, expanded]).count, 1)
		XCTAssertEqual(Set([BLEServiceID(service), BLEServiceID(wide), BLEServiceID(expanded)]).count, 1)
		let level = try XCTUnwrap(service.characteristic(identifier: "2A19"))
		XCTAssertEqual(level, expanded.characteristic(identifier: "00002A19-0000-1000-8000-00805F9B34FB"))
		let custom = try XCTUnwrap(service.characteristic(identifier: "1234abcd"))
		XCTAssertEqual(custom, service.characteristic(identifier: "1234ABCD-0000-1000-8000-00805F9B34FB"))
		let other = try XCTUnwrap(BLEServiceIdentity(identifier: "180A", name: "Battery"))
		XCTAssertNotEqual(service, other)
		XCTAssertNotEqual(level, other.characteristic(identifier: "2A19"))
	}

	func testTypedAssignedNumbersUseTheSameWireIdentityAsText() throws {
		let battery = BLEServiceIdentity(standard: .battery)
		let information = BLEServiceIdentity(standard: .deviceInformation)
		let expandedBattery = try XCTUnwrap(BLEServiceIdentity(identifier: "0000180F-0000-1000-8000-00805F9B34FB", name: "Battery"))
		XCTAssertEqual(battery.identifier.data, Data([0x18, 0x0F]))
		XCTAssertEqual(information.identifier.data, Data([0x18, 0x0A]))
		XCTAssertEqual(battery, expandedBattery)
		XCTAssertEqual(expandedBattery.standardService, .battery)
		XCTAssertFalse(BLEServiceID(battery).composed)

		let level = battery.characteristic(.batteryLevel)
		XCTAssertEqual(level, battery.characteristic(identifier: "2A19"))
		XCTAssertEqual(level, battery.characteristic(identifier: "00002A19-0000-1000-8000-00805F9B34FB"))
		XCTAssertEqual(level.standardCharacteristic, .batteryLevel)
		XCTAssertEqual(information.characteristic(.modelNumber).standardCharacteristic, .modelNumber)
		XCTAssertNotEqual(level, information.characteristic(.batteryLevel))

		let custom = try XCTUnwrap(battery.characteristic(identifier: "00002A19-1111-2222-3333-444455556666"))
		XCTAssertNil(custom.standardCharacteristic)
		let wide = try XCTUnwrap(battery.characteristic(identifier: "12342A19"))
		XCTAssertNil(wide.standardCharacteristic)
		let unknown = try XCTUnwrap(battery.characteristic(identifier: "2A21"))
		XCTAssertNil(unknown.standardCharacteristic)
		XCTAssertNil(BLEServiceIdentity(name: "Fixture").standardService)
	}

	func testInvalidIdentifiersAreRejected() {
		let service = BLEServiceIdentity(name: "Fixture")
		for text in ["", "xyz1", "0x180F", "123456", "not-a-uuid", String(repeating: "x", count: 36)] {
			XCTAssertNil(BLEServiceIdentity(identifier: text, name: "Invalid"))
			XCTAssertNil(service.characteristic(identifier: text))
		}
	}

	func testSamePrefixDifferentNamespacesStayDistinct() throws {
		let service = BLEServiceIdentity(name: "Fixture")
		let component = DeviceAddress(
			component: EmptyComponent(2),
			category: EmptyCategory(2),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.control
		)
		let composed = service.characteristic(for: component)
		let first = try XCTUnwrap(service.characteristic(identifier: "02020001-1234-5678-90AB-112233445566"))
		let second = try XCTUnwrap(service.characteristic(identifier: "02020001-1234-5678-90AB-112233445567"))
		XCTAssertEqual(Set([composed.address, first.address, second.address]).count, 3)
		XCTAssertEqual(composed.address, BLEAddress(component))
		XCTAssertEqual(composed, service.characteristic(identifier: composed.identifier))
		XCTAssertEqual(first.address.bytes.count, 16)
	}

	func testInventoryPreservesDeclaredFlagsAndRepeatedInstances() throws {
		let service = BLEServiceIdentity(name: "Fixture")
		let foreign = try XCTUnwrap(service.characteristic(identifier: "2A19"))
		let declared: CBCharacteristicProperties = [.read, .indicate, .writeWithoutResponse]
		let flags = BLECharacteristicCapabilities(rawValue: declared.rawValue)
		XCTAssertEqual(flags, [.read, .indicate, .writeWithoutResponse])
		let snapshot = BLECharacteristicInventory(entries: [
			.init(identity: foreign, capabilities: flags),
			.init(identity: foreign, capabilities: [.notify])
		])
		XCTAssertEqual(snapshot.entries.count, 2)
		XCTAssertFalse(snapshot.permitsReadiness(composed: true))
		XCTAssertTrue(snapshot.permitsReadiness(composed: false))
		XCTAssertFalse(BLECharacteristicInventory.empty.permitsReadiness(composed: false))
		let mixed = BLECharacteristicInventory(entries: snapshot.entries + [
			.init(identity: service.characteristic(for: DeviceAddress()), capabilities: [.write])
		])
		XCTAssertTrue(mixed.permitsReadiness(composed: true))
	}

	func testPaddingAndAdvertisementPriority() {
		let device = BLEDevice(preview: "Fixture")
		device.updateNames(advertised: " \0Hello World\r\n\0 ", peripheral: " Module\n")
		XCTAssertEqual(device.name, "Hello World")
		XCTAssertEqual(device.peripheralName, "Module")
		device.name = " Panel\0 "
		XCTAssertEqual(device.name, "Panel")
		device.name = "\0\n"
		XCTAssertEqual(device.name, "Hello World")
	}
}
