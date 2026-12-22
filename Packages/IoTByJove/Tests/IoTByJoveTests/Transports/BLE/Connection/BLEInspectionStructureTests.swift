import Foundation
import XCTest
import SBJStructure
@testable import IoTByJove

final class BLEInspectionStructureTests: XCTestCase {
	private func reading(
		_ uuid: Data,
		cached: Data?,
		ambiguous: Bool,
		nomenclature: SBJNomenclature?
	) -> BLECharacteristicReading {
		BLECharacteristicReading(
			id: 0,
			identity: BLECharacteristicIdentity(service: Data([0x18, 0x0F]), characteristic: uuid),
			capabilities: [.read, .notify],
			ambiguous: ambiguous,
			cached: cached,
			failure: nil,
			notifications: .inactive,
			nomenclature: nomenclature
		)
	}

	func testStandardBatteryLevelIsTypedAndValidatesTheWireFormat() throws {
		let battery = Data([0x2A, 0x19])
		let level = reading(battery, cached: Data([100]), ambiguous: false, nomenclature: nil)
		XCTAssertEqual(level.batteryPercent, 100)
		XCTAssertEqual(level.decoded, "100%")
		XCTAssertNil(reading(battery, cached: Data([101]), ambiguous: false, nomenclature: nil).batteryPercent)
		XCTAssertNil(reading(battery, cached: Data([10, 20]), ambiguous: false, nomenclature: nil).batteryPercent)
		XCTAssertNil(reading(battery, cached: nil, ambiguous: false, nomenclature: nil).batteryPercent)
		XCTAssertNil(reading(battery, cached: Data([10]), ambiguous: true, nomenclature: nil).batteryPercent)
		let field = try XCTUnwrap(BLECharacteristicReading.propertyMetadata(for: \.batteryPercent))
		XCTAssertEqual(field.constraints, [.integerRules(.init(range: 0...100))])
		XCTAssertEqual(field.access, .readOnly)
		XCTAssertNoThrow(try level.invariant(at: .root))
	}

	func testCustomUUIDsCannotMasqueradeAsStandardCharacteristics() throws {
		let service = BLEServiceIdentity(standard: .battery)
		for text in ["00002A19-1111-2222-3333-444455556666", "12342A19", "2A21"] {
			let identity = try XCTUnwrap(service.characteristic(identifier: text))
			let row = reading(identity.characteristicBytes, cached: Data([50]), ambiguous: false, nomenclature: nil)
			XCTAssertNil(row.identity.standardCharacteristic)
			XCTAssertNil(row.batteryPercent)
			XCTAssertNil(row.decoded)
			XCTAssertEqual(row.label, row.uuid)
		}
		let serial = try XCTUnwrap(service.characteristic(identifier: "00002A25-1111-2222-3333-444455556666"))
		let row = reading(serial.characteristicBytes, cached: Data("custom".utf8), ambiguous: false, nomenclature: nil)
		XCTAssertFalse(row.isSerialNumber)
		XCTAssertNil(row.decoded)
	}

	func testPrivateCacheRequiresExplicitDisclosure() {
		let serial = reading(Data([0x2A, 0x25]), cached: Data("device-42".utf8), ambiguous: false, nomenclature: nil)
		XCTAssertTrue(serial.isSerialNumber)
		XCTAssertEqual(serial.decoded, "device-42")
		XCTAssertNil(serial.batteryPercent)
		XCTAssertNil(BLECharacteristicReading.propertyMetadata(for: \.cached))
		XCTAssertNil(BLECharacteristicReading.propertyMetadata(for: \.decoded))
		XCTAssertEqual(serial.identity.characteristicUUID, serial.uuid)
		XCTAssertTrue(serial.capabilities.supportsRead)
		XCTAssertTrue(serial.capabilities.supportsUpdates)
		XCTAssertFalse(serial.capabilities.supportsWrite)
	}

	func testObservationComparisonDoesNotDependOnContextualDisplayMetadata() {
		let id = Data([0x2A, 0x19])
		let first = reading(id, cached: Data([42]), ambiguous: false, nomenclature: .init(title: "First"))
		let second = reading(id, cached: Data([42]), ambiguous: false, nomenclature: .init(title: "Second"))
		let changed = reading(id, cached: Data([43]), ambiguous: false, nomenclature: .init(title: "First"))
		XCTAssertTrue(first.sbjStructuralEquals(second))
		XCTAssertNotEqual(first, second)
		XCTAssertFalse(first.sbjStructuralEquals(changed))
	}
}
