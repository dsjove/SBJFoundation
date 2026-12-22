import Foundation
import XCTest
import IoTByJove
import IoTVendors
@testable import IoTFacilities

@MainActor
final class VendorRegistrationTests: XCTestCase {
	func testControllerSessionAndRelaySelection() throws {
		let device = BLEDevice(preview: "Bridge")
		let rule = BLEFacilityRegistration.joveController(device.service, motor: false, lighting: true, relay: true)
		let catalog = FacilityRegistrationIndex([rule], fallback: { _ in return [] })
		let values = catalog.makeFacilities(for: device, service: device.service)
		let controller = try XCTUnwrap(values.first?.facility as? JoveControllerFacility)
		XCTAssertNotNil(controller.transmitter)
		let scanner = ControllerScanner()
		scanner.devices = [device]
		let repository = FacilityRepository()
		repository.addScanner(scanner) { _ in values }
		let entry = try XCTUnwrap(repository.facilities.first)
		entry.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertNil(controller.components?.motor)
		XCTAssertNotNil(controller.components?.lighting)
		let originalComponents = try XCTUnwrap(controller.components)
		let output = try XCTUnwrap(originalComponents.outputs.first)
		XCTAssertFalse(output.request(50))
		let session = controller.sessionID
		entry.disconnect()
		XCTAssertNotEqual(session, controller.sessionID)
		XCTAssertFalse(output.isAvailable)
		XCTAssertTrue((controller.components?.outputs ?? []).isEmpty)
		XCTAssertNil(controller.components)
		device.updatePreviewConnection(.disconnected())
		entry.connect()
		device.updatePreviewConnection(.connected)
		let replacement = try XCTUnwrap(controller.components)
		XCTAssertFalse(replacement.lighting === originalComponents.lighting)
		XCTAssertFalse(output.request(50))
		XCTAssertEqual(controller.operationalStatus.outputs.count, 1)
		repository.shutdown()
	}

	func testCameraNeedsResolvedOrigin() throws {
		let device = MDNSDevice(preview: "Camera")
		let unresolved = BonjourFacilityRegistration.espCamera { _ in nil }
		XCTAssertTrue(FacilityRegistrationIndex([unresolved], fallback: { _ in return [] }).makeFacilities(for: device, service: "espcam").isEmpty)
		let rule = BonjourFacilityRegistration.espCamera { _ in URL(string: "http://camera.local") }
		let values = FacilityRegistrationIndex([rule], fallback: { _ in return [] }).makeFacilities(for: device, service: "espcam")
		let facility = try XCTUnwrap(values.first?.facility as? ESPCameraFacility)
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
