import Foundation
import XCTest
import IoTByJove
import IoTFacilities

@MainActor
final class RFIDObservationTests: XCTestCase {
	func testCurrentReaderFeedbackDoesNotEditRegistry() throws {
		let registry = FacilityRegistry()
		let tag = Data([0xc0, 0x05, 0x1f, 0x3b])
		let record = FacilityRegistryRecord(identity: .rfid(tag), name: "Maersk")
		try registry.save(record)
		var edits = 0
		let subscription = registry.observeChanges { edits += 1 }
		defer { subscription.cancel() }
		let repository = FacilityRepository(registry: registry)
		let west = BLEDevice(preview: "West")
		let east = BLEDevice(preview: "East")
		let scanner = StationScanner()
		scanner.devices = [west, east]
		repository.addScanner(scanner) { device in
			RFIDStation(device: device, location: device.name, address: .init(), hasDisplay: true)
		}
		defer { repository.shutdown() }
		let westEntry = try XCTUnwrap(repository.facilities.first { $0.id.device == west.id })
		let eastEntry = try XCTUnwrap(repository.facilities.first { $0.id.device == east.id })
		let westStation = try XCTUnwrap(westEntry.facility as? RFIDStation)
		let eastStation = try XCTUnwrap(eastEntry.facility as? RFIDStation)
		let system = FacilitySystem(repository: repository)

		XCTAssertTrue(repository.currentRFIDObservations.isEmpty)
		westEntry.connect()
		west.updatePreviewConnection(.connected)
		let westReader = try XCTUnwrap(westStation.components?.reader)
		westReader.receive(.init(reader: 1, timeStampMS: 10, id: tag))
		XCTAssertEqual(repository.currentRFIDObservations(for: tag).first?.station, west.id)
		XCTAssertEqual(system.report().status.readerSamples.first?.equipment, "Maersk")

		// Different readers report the same tag, not new equipment or an
		// inferred last location. The registry remains unchanged.
		eastEntry.connect()
		east.updatePreviewConnection(.connected)
		let eastReader = try XCTUnwrap(eastStation.components?.reader)
		eastReader.receive(.init(reader: 9, timeStampMS: 50, id: tag))
		XCTAssertEqual(Set(repository.currentRFIDObservations(for: tag).map(\.station)), Set([west.id, east.id]))
		westReader.receive(.init(reader: 1, timeStampMS: 100, id: Data()))
		XCTAssertEqual(repository.currentRFIDObservations(for: tag).map(\.station), [east.id])
		eastEntry.disconnect()
		XCTAssertTrue(repository.currentRFIDObservations.isEmpty)
		XCTAssertTrue(system.report().status.readerSamples.isEmpty)
		eastReader.receive(.init(reader: 9, timeStampMS: 101, id: tag))
		XCTAssertTrue(repository.currentRFIDObservations.isEmpty)

		// Unknown feedback does not implicitly register a tag.
		westReader.receive(.init(reader: 1, timeStampMS: 200, id: Data([7])))
		XCTAssertEqual(repository.currentRFIDObservations.first?.sample.rfid.id, Data([7]))
		XCTAssertNil(registry.record(tag: Data([7])))
		westEntry.disconnect()
		XCTAssertTrue(repository.currentRFIDObservations.isEmpty)
		XCTAssertEqual(registry.records, [record])
		XCTAssertEqual(edits, 0)
	}
}

@MainActor
private final class StationScanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}
