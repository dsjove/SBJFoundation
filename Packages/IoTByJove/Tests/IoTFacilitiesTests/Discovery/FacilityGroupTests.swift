import Foundation
import XCTest
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJStructure

@MainActor
private final class GroupScanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}

@MainActor
final class FacilityGroupTests: XCTestCase {
	func testTypedGroupHasStaticDefinitionAndTracksActualDiscoveries() throws {
		let repository = FacilityRepository()
		let scanner = GroupScanner()
		let group = BLEFacilityGroup<InspectionFacility>(repository: repository, registrations: [])
		let other = BLEFacilityGroup<CircuitCubeFacility>(repository: repository, registrations: [])
		let declaration = try XCTUnwrap(BLEFacilityGroup<InspectionFacility>.sbjProperties.first { $0.sourceName == "facilities" })
		XCTAssertTrue(declaration.valueType == [InspectionFacility].self)
		XCTAssertEqual(declaration.access, .readOnly)
		XCTAssertTrue(group.facilities.isEmpty)
		XCTAssertFalse(group.hasContent)

		repository.addScanner(scanner, presentFacilities: true) {
			InspectionFacility(device: $0, icon: .generic)
		}
		let device = BLEDevice(preview: "Inspection")
		scanner.devices = [device]
		repository.refresh()
		let entry = try XCTUnwrap(repository.facilities.first)
		let model = try XCTUnwrap(group.facilities.first)
		XCTAssertTrue(entry.facility === model)
		XCTAssertTrue(group.hasContent)
		XCTAssertEqual(SBJCollectionItemIdentification.declaredName(for: model), entry.name)
		XCTAssertTrue(other.facilities.isEmpty)
		XCTAssertFalse(other.hasContent)
		let live = try XCTUnwrap(declaration.value(in: group) as? [InspectionFacility])
		XCTAssertTrue(live.first === model)
		XCTAssertEqual(device.connectionState, .disconnected())

		scanner.devices = []
		repository.refresh()
		XCTAssertTrue(group.facilities.isEmpty)
		XCTAssertFalse(group.hasContent)
		XCTAssertTrue(entry.isRemoved)
		repository.shutdown()
	}
}
