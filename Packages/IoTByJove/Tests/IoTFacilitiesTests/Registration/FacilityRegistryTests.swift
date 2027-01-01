import Foundation
import XCTest
import IoTByJove
import IoTVendors
@testable import IoTFacilities

@MainActor
final class FacilityRegistryTests: XCTestCase {
	func testIdentityAndLabelAreIndependentOfBinding() throws {
		let registry = FacilityRegistry()
		let original = FacilityRegistryRecord(
			identity: .name("Locomotive 9"), binding: .init(facility: UUID()),
			name: "Westbound", secondaryRFID: Data([0, 1, 2, 3])
		)
		try registry.save(original)
		var moved = original
		moved.binding = .init(facility: UUID())
		moved.name = "Eastbound"
		try registry.save(moved)
		XCTAssertNil(registry.record(binding: try XCTUnwrap(original.binding)))
		XCTAssertEqual(registry.record(binding: try XCTUnwrap(moved.binding))?.identity, .name("Locomotive 9"))
		XCTAssertEqual(registry.record(tag: Data([0, 1, 2, 3]))?.id, original.id)
		XCTAssertEqual(registry.records.count, 1)
	}

	func testConflictsAreAtomicAndUIDLengthMatters() throws {
		let registry = FacilityRegistry()
		let first = FacilityRegistryRecord(identity: .rfid(Data([1, 2, 3, 4])))
		let second = FacilityRegistryRecord(identity: .name("Car"), secondaryRFID: Data([1, 2, 3, 4, 0, 0, 0]))
		try registry.replace(with: [first, second])
		var duplicate = second
		duplicate.secondaryRFID = first.rfid
		XCTAssertThrowsError(try registry.save(duplicate)) {
			XCTAssertEqual($0 as? FacilityRegistry.Conflict, .duplicateRFID)
		}
		XCTAssertThrowsError(try registry.save(.init(identity: .name("Car"))))
		XCTAssertThrowsError(try registry.save(.init(identity: .rfid(Data([0, 0, 0, 0])))))
		XCTAssertEqual(registry.records, [first, second])
	}

	func testScopedRolesDoNotAliasAndUnscopedBindingConflicts() throws {
		let registry = FacilityRegistry()
		let role = UUID(), a = UUID(), b = UUID()
		let first = FacilityRegistryRecord(binding: .init(facility: role, sourceDevice: a), name: "West motor")
		let second = FacilityRegistryRecord(binding: .init(facility: role, sourceDevice: b), name: "East motor")
		try registry.replace(with: [first, second])
		XCTAssertNil(registry.record(facility: role))
		XCTAssertEqual(registry.record(facility: role, sourceDevice: a)?.id, first.id)
		XCTAssertEqual(registry.record(facility: role, sourceDevice: b)?.id, second.id)
		XCTAssertThrowsError(try registry.save(.init(binding: .init(facility: role)))) {
			XCTAssertEqual($0 as? FacilityRegistry.Conflict, .duplicateBinding)
		}
	}

	func testPassiveRecordsAndDurableRecipientAuthorization() throws {
		let registry = FacilityRegistry()
		let recipient = FacilityRegistryBinding(facility: UUID())
		var station = FacilityRegistryRecord(binding: recipient)
		var matrix = ArduinoR4Matrix()
		matrix[1, 2] = true
		let tag = Data([0, 0, 0, 1])
		let wagon = FacilityRegistryRecord(identity: .rfid(tag), matrix: matrix)
		let blank = ArduinoR4Matrix()
		try registry.replace(with: [station, wagon])
		XCTAssertNil(registry.arduinoRFIDProjection(for: recipient, persisted: registry.records, defaultMatrix: blank))
		station.publishesRFIDRegistry = true
		let prior = registry.records
		try registry.save(station)
		XCTAssertNil(registry.arduinoRFIDProjection(for: recipient, persisted: prior, defaultMatrix: blank))
		let saved = registry.records
		XCTAssertEqual(registry.arduinoRFIDProjection(for: recipient, persisted: saved, defaultMatrix: blank),
			[ArduinoRFIDRegistration(tag: tag, logo: matrix)])
		// An unsaved edit does not replace the table.
		registry.remove(wagon.id)
		XCTAssertEqual(registry.arduinoRFIDProjection(for: recipient, persisted: saved, defaultMatrix: blank)?.count, 1)
		XCTAssertEqual(registry.arduinoRFIDProjection(for: recipient, persisted: registry.records, defaultMatrix: blank), [])
		station.publishesRFIDRegistry = false
		try registry.save(station)
		XCTAssertNil(registry.arduinoRFIDProjection(for: recipient, persisted: saved, defaultMatrix: blank))
	}

	func testStationIdleImageUsesSavedRecipientRecord() throws {
		let registry = FacilityRegistry()
		let recipient = FacilityRegistryBinding(facility: UUID())
		let blank = ArduinoR4Matrix()
		var diamond = try ArduinoR4Matrix(packed: [0x06009010, 0x82042041, 0x08090060])
		let fallback = diamond
		diamond[0, 0].toggle()
		var station = FacilityRegistryRecord(binding: recipient, matrix: diamond, publishesRFIDRegistry: true)
		let tag = Data([1, 2, 3, 4])
		let wagon = FacilityRegistryRecord(identity: .rfid(tag))
		try registry.replace(with: [station, wagon])
		let saved = registry.records
		station.matrix = nil
		try registry.save(station)
		let projection = registry.arduinoRFIDTable(for: recipient, persisted: saved,
			defaultMatrix: blank, defaultIdleMatrix: fallback)
		XCTAssertEqual(projection?.idleLogo, diamond)
		XCTAssertEqual(projection?.entries, [.init(tag: tag, logo: blank)])
		XCTAssertEqual(registry.arduinoRFIDTable(for: recipient, persisted: registry.records,
			defaultMatrix: blank, defaultIdleMatrix: fallback)?.idleLogo, fallback)
		station.publishesRFIDRegistry = false
		try registry.save(station)
		XCTAssertNil(registry.arduinoRFIDTable(for: recipient, persisted: saved,
			defaultMatrix: blank, defaultIdleMatrix: fallback))
	}

	func testRebindingRevokesPublisher() throws {
		let registry = FacilityRegistry()
		var station = FacilityRegistryRecord(binding: .init(facility: UUID()), publishesRFIDRegistry: true)
		try registry.save(station)
		station.binding = .init(facility: UUID())
		try registry.save(station)
		XCTAssertEqual(registry.record(id: station.id)?.publishesRFIDRegistry, false)
	}

	func testNameMatchesPreserveLogicalRolesAndRequireUniqueName() throws {
		let registry = FacilityRegistry()
		let role = UUID()
		let first = FacilityRegistryBinding(facility: role, sourceDevice: UUID())
		let second = FacilityRegistryBinding(facility: role, sourceDevice: UUID())
		try registry.save(.init(identity: .name("Train 9"), binding: first, name: "Locomotive"))
		XCTAssertEqual(registry.nameMatches("Train 9", discovered: []), [first])
		XCTAssertEqual(registry.nameMatches("Locomotive", discovered: [(name: "Locomotive", binding: first)]), [first])
		XCTAssertEqual(registry.nameMatches("Locomotive", discovered: [(name: "Locomotive", binding: second)]), [first, second])
		XCTAssertTrue(registry.nameMatches("locomotive", discovered: []).isEmpty)
		XCTAssertEqual(registry.records.count, 1) // Looking for names never registers.
	}

	func testMergeRFIDAndBLEPreservesImagesStableIdentityAndRecordID() throws {
		let registry = FacilityRegistry()
		let tag = Data([0xc0, 0x05, 0x1f, 0x3b])
		var matrix = ArduinoR4Matrix()
		matrix[1, 2] = true
		let train = FacilityRegistryRecord(identity: .rfid(tag), name: "Train 9", matrix: matrix)
		let binding = FacilityRegistryBinding(facility: UUID(), sourceDevice: UUID())
		let ble = FacilityRegistryRecord(identity: .name("Train 9"), binding: binding, name: "Train 9")
		try registry.replace(with: [train, ble])
		var draft = train
		draft.binding = binding
		try registry.mergeRFIDRegistration(draft, with: ble)
		let merged = try XCTUnwrap(registry.record(tag: tag))
		XCTAssertEqual(registry.records.count, 1)
		XCTAssertEqual(merged.id, train.id)
		XCTAssertEqual(merged.identity, ble.identity)
		XCTAssertEqual(merged.secondaryRFID, tag)
		XCTAssertEqual(merged.matrix, matrix)
		XCTAssertEqual(registry.record(binding: binding), merged)
	}

	func testMergeRejectsConflictingImagesOrOtherTagWithoutMutation() throws {
		let registry = FacilityRegistry()
		let tag = Data([1, 2, 3, 4])
		let train = FacilityRegistryRecord(identity: .rfid(tag), matrix: ArduinoR4Matrix())
		var matrix = ArduinoR4Matrix()
		matrix[1, 2] = true
		var ble = FacilityRegistryRecord(binding: .init(facility: UUID()), matrix: matrix)
		try registry.replace(with: [train, ble])
		var draft = train
		draft.binding = ble.binding
		XCTAssertThrowsError(try registry.mergeRFIDRegistration(draft, with: ble)) {
			XCTAssertEqual($0 as? FacilityRegistry.Conflict, .imageConflict)
		}
		XCTAssertEqual(registry.records, [train, ble])
		ble.secondaryRFID = Data([5, 6, 7, 8])
		try registry.save(ble)
		XCTAssertThrowsError(try registry.mergeRFIDRegistration(draft, with: ble)) {
			XCTAssertEqual($0 as? FacilityRegistry.Conflict, .associationConflict)
		}
		XCTAssertEqual(registry.records, [train, ble])
	}

	func testRecordRoundTripAndInvalidImageRejection() throws {
		var record = FacilityRegistryRecord(identity: .hardware(namespace: "serial", value: "ABC"),
			name: "Test", secondaryRFID: Data([1, 2, 3, 4]), matrix: ArduinoR4Matrix())
		let encoded = try JSONEncoder().encode(record)
		XCTAssertEqual(try JSONDecoder().decode(FacilityRegistryRecord.self, from: encoded), record)
		record.matrixBytes = Data([0])
		XCTAssertThrowsError(try FacilityRegistry.validated([record]))
		record.matrix = ArduinoR4Matrix()
		record.png = Data([137, 80, 78, 71, 13, 10, 26, 10, 0])
		XCTAssertThrowsError(try FacilityRegistry.validated([record]))
	}
}
