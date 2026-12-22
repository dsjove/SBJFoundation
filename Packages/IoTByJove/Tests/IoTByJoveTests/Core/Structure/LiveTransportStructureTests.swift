import Foundation
import XCTest
import SBJStructure
import SBJLocalization
import IoTByJove

@MainActor
final class LiveTransportStructureTests: XCTestCase {
	func testNameMetadataMutatesSharedApplicationLabelWithoutVendorWrite() throws {
		var writes = 0
		var names = DeviceNames(advertised: "Advertised", write: {
			writes += 1
			return .verified($0)
		})
		let original = names
		let field = try XCTUnwrap(DeviceNames.propertyMetadata(for: \.reported))
		let writable = try XCTUnwrap(field.mutableProperty())
		XCTAssertTrue(writable.setValue(Optional(" Panel ") as Any, in: &names))
		XCTAssertTrue(original === names)
		XCTAssertEqual(original.displayName, "Panel")
		XCTAssertEqual(writes, 0)
		XCTAssertEqual(DeviceNames.propertyMetadata(for: \.api)?.access, .readOnly)
		XCTAssertFalse(DeviceNames.sbjProperties.contains { ["reader", "writer", "didChange"].contains($0.sourceName) })
	}

	func testNameDefaultsAndLiveIdentityAreIndependentOfCallbacks() throws {
		let first = try XCTUnwrap(DeviceNames.sbjDefaultValue())
		let second = try XCTUnwrap(DeviceNames.sbjDefaultValue())
		XCTAssertFalse(first === second)
		XCTAssertEqual(first.displayName, "Device")
		XCTAssertFalse((first as Any) is any SBJStructuralComparable)
		XCTAssertTrue(first.hasContent)
		XCTAssertTrue((first as Any) is any SBJInvariantCheckable)
		first.setAPI(read: { "First" })
		second.setAPI(read: { "Second" })
		XCTAssertTrue(first.canReadAPIName)
		XCTAssertTrue(second.canReadAPIName)
		second.reported = "Panel"
		XCTAssertEqual(first.displayName, "Device")
		XCTAssertEqual(second.displayName, "Panel")
		XCTAssertFalse(SBJStructuralCompare.equals(first, first))
	}

	func testLocalControlledPropertyUsesExistingSetterAndFeedback() throws {
		var property = LocalControlledProperty(defaultValue: 1)
		XCTAssertFalse((property as Any) is any SBJStructuralComparable)
		XCTAssertTrue(property.hasContent)
		let original = property
		let field = try XCTUnwrap(LocalControlledProperty<Int>.propertyMetadata(for: \.control))
		let writable = try XCTUnwrap(field.mutableProperty())
		XCTAssertTrue(writable.setValue(9, in: &property))
		XCTAssertTrue(original === property)
		XCTAssertEqual(property.control, 9)
		XCTAssertEqual(property.feedback, 9)
		XCTAssertEqual(property.feedbackOrigin, .local)
		XCTAssertNil(property.reportedFeedback)
		XCTAssertEqual(LocalControlledProperty<Int>.propertyMetadata(for: \.feedback)?.access, .readOnly)
		property.reset()
		XCTAssertEqual(property.feedback, 1)
	}

	func testTransformedMetadataUsesTheActualDeduplicatedControlStrategy() throws {
		var sent: [Int8] = []
		var property = TransformedProperty(sendControl: { sent.append($0); return nil },
			transformer: ScaledTransformer<Int8>(10), defaultValue: 0)
		let field = try XCTUnwrap(TransformedProperty<ScaledTransformer<Int8>>.propertyMetadata(for: \.control))
		XCTAssertEqual(field.info?.title, IoTNomenclature.iotControl.title)
		XCTAssertFalse(TransformedProperty<ScaledTransformer<Int8>>.sbjProperties.contains { $0.sourceName == "sendControl" })
		let writable = try XCTUnwrap(field.mutableProperty())
		XCTAssertTrue(writable.setValue(0.71, in: &property))
		XCTAssertTrue(writable.setValue(0.79, in: &property))
		XCTAssertEqual(sent, [7])
		XCTAssertEqual(property.feedbackOrigin, .unavailable)
		property.receiveFeedback(encodedValue: -4)
		XCTAssertEqual(property.feedback, -0.4)
		XCTAssertEqual(property.feedbackOrigin, .received)
	}

	func testBLEMetadataInspectsLiveStateWithoutConnectionCommand() throws {
		var requests: [Bool] = []
		let device = BLEDevice(name: "Panel", deviceID: UUID(), service: BLEServiceIdentity(name: "Fixture")) {
			requests.append($0)
		}
		XCTAssertFalse((device as Any) is any SBJStructuralComparable)
		XCTAssertTrue(device.hasContent)
		device.reportedName = "Local label"
		XCTAssertEqual(device.name, "Local label")
		XCTAssertEqual(device.names.reported, "Local label")
		XCTAssertFalse(BLEDevice.sbjProperties.contains { ["name", "reportedName", "hardwareName", "advertisedName"].contains($0.sourceName) })
		XCTAssertEqual(BLEDevice.propertyMetadata(for: \.names)?.info?.title, DeviceNames.nomenclature.title)
		let names = try XCTUnwrap(BLEDevice.propertyMetadata(for: \.names))
		XCTAssertTrue((names.value(in: device) as? DeviceNames) === device.names)
		XCTAssertEqual(BLEDevice.propertyMetadata(for: \.connectionState)?.access, .readOnly)
		let inventory = try XCTUnwrap(BLEDevice.propertyMetadata(for: \.discoveredCharacteristics))
		XCTAssertEqual(inventory.access, .readOnly)
		XCTAssertEqual((inventory.value(in: device) as? [BLECharacteristicReading])?.count, 0)
		XCTAssertTrue(requests.isEmpty)

		let connect = try XCTUnwrap(BLEDevice.sbjMethods.first { $0.definition.sourceName == "connect" })
		XCTAssertEqual(connect.definition.effect, .externalCommand)
		XCTAssertEqual(BLEDevice.sbjMethods.first { $0.definition.sourceName == "disconnect" }?.definition.effect, .externalCommand)
		let result = try connect.invoking(on: device, arguments: [])
		XCTAssertTrue(result.receiver === device)
		XCTAssertEqual(requests, [true])
	}

	func testDiscoveryMetadataDoesNotRequireStartingRadios() throws {
		XCTAssertEqual(BLEClient.propertyMetadata(for: \.devices)?.access, .readOnly)
		XCTAssertEqual(BLEClient.propertyMetadata(for: \.radioState)?.access, .readOnly)
		XCTAssertEqual(MDNSClient.propertyMetadata(for: \.devices)?.access, .readOnly)
		let device = MDNSDevice(preview: "Fixture")
		XCTAssertTrue(device.hasContent)
		device.name = "Local label"
		XCTAssertEqual(device.names.reported, "Local label")
		XCTAssertFalse(MDNSDevice.sbjProperties.contains { ["name", "reportedName", "hardwareName", "advertisedName"].contains($0.sourceName) })
		XCTAssertFalse((device as Any) is any SBJStructuralComparable)
		let names = try XCTUnwrap(MDNSDevice.propertyMetadata(for: \.names))
		XCTAssertTrue((names.value(in: device) as? DeviceNames) === device.names)
		XCTAssertNil(MDNSDevice.propertyMetadata(for: \.endpoint))
		XCTAssertNil(MDNSDevice.propertyMetadata(for: \.advertisedData))
	}

	func testServiceWireIdentityAndStructuralEquivalenceAreDistinct() throws {
		let first = try XCTUnwrap(BLEServiceIdentity(identifier: "180F", name: "Battery"))
		let second = try XCTUnwrap(BLEServiceIdentity(identifier: "0000180F-0000-1000-8000-00805F9B34FB", name: "Battery"))
		let renamed = try XCTUnwrap(BLEServiceIdentity(identifier: "180F", name: "Power"))
		XCTAssertEqual(first, second)
		XCTAssertTrue(first.sbjStructuralEquals(second))
		XCTAssertEqual(first, renamed)
		XCTAssertFalse(first.sbjStructuralEquals(renamed))
		XCTAssertEqual(first.serviceUUID, second.serviceUUID)
		XCTAssertNil(BLEServiceIdentity.propertyMetadata(for: \.identifier))
	}
}
