import Foundation
import XCTest
import IoTByJove
import IoTFacilities

@MainActor
final class RFIDLocationTests: XCTestCase {
	func testPoweredDownCubeCanBeLocatedWithoutConnecting() throws {
		let locations = RFIDLocations()
		let cube = BLEDevice(preview: "Panel")
		let facility = CircuitCubeFacility(device: cube, wiring: try CircuitCubeWiring([]), locations: locations, delivery: .paced)
		try locations.assign(tag: Data([1]), to: cube.id, name: "Panel")
		let station = UUID()
		let event = SampledRFIDDetection(
			date: Date(timeIntervalSince1970: 1_000),
			count: 1,
			anotherRound: true,
			rfid: .init(reader: 3, timeStampMS: 12, id: Data([1]))
		)
		locations.record(event, station: station, location: "Depot")
		XCTAssertEqual(facility.lastSeen?.sample, event)
		XCTAssertNil(facility.session)
		XCTAssertTrue(cube.connectionState.isDisconnected)
		let system = FacilitySystem(repository: FacilityRepository(), locations: locations, radio: { "" }, disclose: { _ in false })
		let report = system.report(selected: nil)
		XCTAssertEqual(report.status.sightings.first?.location, "Depot")
		XCTAssertTrue(report.status.stopTargets.isEmpty)
		XCTAssertTrue(report.status.devices.isEmpty)
		let data = try JSONEncoder().encode(report.status)
		XCTAssertEqual(try JSONDecoder().decode(SystemStatus.self, from: data), report.status)
		locations.unassign(cube.id)
		XCTAssertNil(facility.lastSeen)
	}

	func testTagLengthIdentityAndHostTimeOrdering() throws {
		let registry = RFIDLocations()
		let a = UUID(), b = UUID()
		try registry.assign(tag: Data([1]), to: a, name: nil)
		try registry.assign(tag: Data([1, 0]), to: b, name: nil)
		XCTAssertThrowsError(try registry.assign(tag: Data([1]), to: UUID(), name: nil))
		XCTAssertThrowsError(try registry.assign(tag: Data([2]), to: a, name: nil))
		XCTAssertThrowsError(try registry.assign(tag: Data([0]), to: UUID(), name: nil))
		let now = Date()
		registry.record(.init(date: now, count: 1, anotherRound: true, rfid: .init(reader: 2, timeStampMS: 1, id: Data([1]))),
			station: UUID(), location: "West")
		registry.record(.init(date: now.addingTimeInterval(-5), count: 1, anotherRound: true, rfid: .init(reader: 1, timeStampMS: 900, id: Data([1]))),
			station: UUID(), location: "East")
		XCTAssertEqual(registry.lastSeen(a)?.location, "West")
		XCTAssertNil(registry.lastSeen(b))
	}

	func testStationClosesItsSubscription() throws {
		let locations = RFIDLocations()
		let device = BLEDevice(preview: "Station")
		let reader = RFIDStation(device: device, location: "Platform", locations: locations, address: .init(), hasDisplay: true)
		let repository = FacilityRepository()
		let scanner = StationScanner()
		scanner.devices = [device]
		repository.addScanner(scanner) { _ in [reader] }
		let entry = try XCTUnwrap(repository.facilities.first)
		entry.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertNotNil(reader.components?.display)
		let producer = try XCTUnwrap(reader.components?.reader)
		producer.receive(.init(reader: 2, timeStampMS: 0, id: Data([9])))
		XCTAssertEqual(locations.latest?.sample.rfid.id, Data([9]))
		entry.disconnect()
		XCTAssertNil(reader.components?.reader)
		XCTAssertNil(reader.components?.display)
		producer.receive(.init(reader: 3, timeStampMS: 0, id: Data([8])))
		XCTAssertEqual(locations.latest?.sample.rfid.id, Data([9]))
		repository.shutdown()
	}
}

@MainActor
private final class StationScanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}
