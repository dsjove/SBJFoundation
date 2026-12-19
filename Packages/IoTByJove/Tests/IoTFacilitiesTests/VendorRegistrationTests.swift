import Foundation
import XCTest
import IoTByJove
import IoTVendors
import IoTFacilities

@MainActor
final class VendorRegistrationTests: XCTestCase {
	func testControllerSessionAndRelaySelection() throws {
		let device = BLEDevice(preview: "Bridge")
		let rule = BLEFacilityRegistration.joveController(device.service, motor: false, relay: true)
		let catalog = FacilityCatalog([rule])
		let values = catalog.makeFacilities(for: device, service: device.service)
		let controller = try XCTUnwrap(values.first as? JoveBLEFacility)
		XCTAssertNotNil(controller.transmitter)
		let scanner = ControllerScanner()
		scanner.devices = [device]
		let repository = FacilityRepository()
		repository.addScanner(scanner) { _ in values }
		let entry = try XCTUnwrap(repository.facilities.first)
		entry.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertNil(controller.motor)
		XCTAssertNotNil(controller.lighting)
		let output = try XCTUnwrap(controller.outputs.first)
		XCTAssertFalse(output.request(50))
		let session = controller.sessionID
		entry.disconnect()
		XCTAssertNotEqual(session, controller.sessionID)
		XCTAssertFalse(output.isAvailable)
		XCTAssertTrue(controller.outputs.isEmpty)
		repository.shutdown()
	}

	func testCameraNeedsResolvedOrigin() throws {
		let device = MDNSDevice(preview: "Camera")
		let unresolved = BonjourFacilityRegistration.espCamera { _ in nil }
		XCTAssertTrue(FacilityCatalog([unresolved]).makeFacilities(for: device, service: "espcam").isEmpty)
		let rule = BonjourFacilityRegistration.espCamera { _ in URL(string: "http://camera.local") }
		let values = FacilityCatalog([rule]).makeFacilities(for: device, service: "espcam")
		let facility = try XCTUnwrap(values.first as? ESPCameraFacility)
		XCTAssertTrue(facility.light.isAvailable)
		facility.didRemove()
		XCTAssertFalse(facility.light.request(100))
	}
}

@MainActor
private final class ControllerScanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}
