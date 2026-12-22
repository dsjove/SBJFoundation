import XCTest
import Foundation
import IoTByJove
import IoTFacilities
import SBJStructure
import SBJStructuredSemantics
@testable import IoTAI

@MainActor
private final class Scanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}

@MainActor
final class FacilityDocumentTests: XCTestCase {
	func testSharedCatalogAndNavigationUseConcreteFacilityModels() throws {
		let repository = FacilityRepository()
		let scanner = Scanner()
		let group = BLEFacilityGroup<InspectionFacility>(repository: repository, registrations: [])
		let catalog = SBJStructuralSemanticCatalog(
			type: BLEFacilityGroup<InspectionFacility>.self,
			options: .all,
			maximumDepth: 16,
			branch: []
		)
		let collection = try XCTUnwrap(catalog.declaration(at: [.property("facilities")]))
		let device = try XCTUnwrap(catalog.declaration(at: [.property("facilities"), .member, .property("device")]))
		XCTAssertTrue(device.declaredType == BLEDevice.self)
		XCTAssertNil(catalog.declaration(at: [.property("registrations")]))
		let declared = SBJPathNavigation(catalog: catalog, source: .declarations, limit: 1000)
		XCTAssertTrue(try declared.describe(.init(keys: [])).children.contains(collection.primaryName))
		XCTAssertTrue(group.facilities.isEmpty)

		repository.addScanner(scanner, presentFacilities: true) { InspectionFacility(device: $0, icon: .generic) }
		let first = BLEDevice(preview: "Panel")
		scanner.devices = [first]
		repository.refresh()
		let live = SBJPathNavigation(catalog: catalog, source: .snapshot(group), limit: 1000)
		let keys = try live.describe(.init(keys: [collection.primaryName])).children
		let name = try XCTUnwrap(repository.facilities.first?.name)
		XCTAssertEqual(keys, [name])
		let node = try live.locate(.init(keys: [collection.primaryName, name, device.primaryName]))
		XCTAssertTrue((node.occurrence?.value as? BLEDevice) === first)
		XCTAssertEqual(first.connectionState, .disconnected())

		scanner.devices = [first, BLEDevice(preview: "Panel")]
		repository.refresh()
		let duplicate = SBJPathNavigation(catalog: catalog, source: .snapshot(group), limit: 1000)
		XCTAssertThrowsError(try duplicate.locate(.init(keys: [collection.primaryName, name])))
		repository.shutdown()
	}

	func testCurrentRootAndReadOnlyDocumentInvalidateOnReplacement() throws {
		let repository = FacilityRepository()
		let scanner = Scanner()
		let device = BLEDevice(preview: "Reader")
		scanner.devices = [device]
		repository.addScanner(scanner, presentFacilities: true) { InspectionFacility(device: $0, icon: .generic) }
		let root = try XCTUnwrap(repository.facilities.first?.facility as? InspectionFacility)
		var current: InspectionFacility? = root
		let document = FacilityDocument<InspectionFacility> { current.map { ($0, repository) } }
		let initial = try XCTUnwrap(document.read())
		XCTAssertTrue(initial.content === root)
		XCTAssertFalse(initial.allowsEditing)
		XCTAssertEqual(document.read()?.version, initial.version)

		let replacement = BLEDevice(name: "Reader", deviceID: device.id, service: device.service, makeConnection: { _ in })
		scanner.devices = [replacement]
		repository.refresh()
		current = try XCTUnwrap(repository.facilities.first?.facility as? InspectionFacility)
		let updated = try XCTUnwrap(document.read())
		XCTAssertNotEqual(updated.id, initial.id)
		XCTAssertTrue(updated.content === current)
		current = nil
		XCTAssertNil(document.read())
		repository.shutdown()
	}

	func testConnectionOwnershipAndDiscoveryChangeInvalidatePaths() throws {
		let repository = FacilityRepository()
		let scanner = Scanner()
		let device = BLEDevice(preview: "Reader")
		scanner.devices = [device]
		repository.addScanner(scanner, presentFacilities: true) { InspectionFacility(device: $0, icon: .generic) }
		let entry = try XCTUnwrap(repository.facilities.first)
		let root = try XCTUnwrap(entry.facility as? InspectionFacility)
		let document = FacilityDocument<InspectionFacility> { (root, repository) }
		let initial = try XCTUnwrap(document.read())
		entry.connect()
		device.updatePreviewConnection(.connected)
		let connected = try XCTUnwrap(document.read())
		XCTAssertEqual(initial.id, connected.id)
		XCTAssertGreaterThan(connected.revision, initial.revision)
		entry.disconnect()
		device.updatePreviewConnection(.disconnected())
		entry.connect()
		device.updatePreviewConnection(.connected)
		let reacquired = try XCTUnwrap(document.read())
		XCTAssertGreaterThan(reacquired.revision, connected.revision)
		scanner.devices = []
		repository.refresh()
		XCTAssertGreaterThan(try XCTUnwrap(document.read()).revision, reacquired.revision)
		repository.shutdown()
	}
}
