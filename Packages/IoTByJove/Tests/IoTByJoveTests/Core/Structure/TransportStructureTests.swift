import Foundation
import XCTest
import IoTByJove
import SBJStructure
import SBJLocalization

final class TransportStructureTests: XCTestCase {
	func testRFIDMetadataMatchesWireLimitAndDoesNotChangeEncoding() throws {
		let tag = Data(repeating: 0xAB, count: 255)
		let reading = RFIDDetection(reader: 7, timeStampMS: 42, id: tag)
		let metadata = try XCTUnwrap(RFIDDetection.propertyMetadata(for: \.id))
		XCTAssertEqual(metadata.access, .readOnly)
		XCTAssertEqual(metadata.info?.title, IoTNomenclature.iotRfidTag.title)
		XCTAssertEqual(metadata.constraints, [.dataRules(.init(max: 255))])
		XCTAssertEqual(CountedBytes.propertyMetadata(for: \.id)?.constraints, metadata.constraints)
		XCTAssertNoThrow(try reading.invariant(at: .root))
		XCTAssertEqual(reading.pack(), Data([7, 0, 0, 0, 42, 0, 0, 0, 255]) + tag)
		let oversized = RFIDDetection(reader: 7, timeStampMS: 42, id: Data(repeating: 1, count: 256))
		XCTAssertThrowsError(try oversized.invariant(at: .root))
		XCTAssertThrowsError(try CountedBytes(oversized.id))
		XCTAssertNoThrow(try RFIDDetection(reader: 0, timeStampMS: 0, id: Data()).invariant(at: .root))
	}

	func testRFIDSampleCountAndNestedValidation() throws {
		let detection = RFIDDetection(reader: 2, timeStampMS: 15, id: Data([1]))
		let date = Date(timeIntervalSince1970: 1000)
		let sample = SampledRFIDDetection(date: date, count: 1, anotherRound: true, rfid: detection)
		XCTAssertNoThrow(try sample.invariant(at: .root))
		XCTAssertThrowsError(try SampledRFIDDetection(date: date, count: 0, anotherRound: false, rfid: detection).invariant(at: .root))
		XCTAssertEqual(SampledRFIDDetection.propertyMetadata(for: \.count)?.constraints, [.integerRules(.init(min: 1))])
		XCTAssertEqual(SampledRFIDDetection.propertyMetadata(for: \.date)?.info?.title, IoTNomenclature.iotRfidReceived.title)
		let invalid = RFIDDetection(reader: 2, timeStampMS: 15, id: Data(repeating: 1, count: 256))
		XCTAssertThrowsError(try SampledRFIDDetection(date: date, count: 1, anotherRound: true, rfid: invalid).invariant(at: .root))
	}

	func testAddressDefinitionDescribesWireBytesWithoutExposingProtocolStorage() throws {
		let address = DeviceAddress(
			component: EmptyComponent(2),
			category: EmptyCategory(3),
			subCategory: EmptySubCategory(4),
			channel: PropertyChannel.control
		)
		XCTAssertEqual(address.pack(), Data([2, 3, 4, 1]))
		let fields = DeviceAddress.sbjProperties
		XCTAssertEqual(fields.map(\.sourceName), ["componentCode", "categoryCode", "subcategoryCode", "channelCode"])
		XCTAssertTrue(fields.allSatisfy { $0.access == .readOnly })
		XCTAssertEqual(address.componentCode, 2)
		XCTAssertEqual(address.categoryCode, 3)
		XCTAssertEqual(address.subcategoryCode, 4)
		XCTAssertEqual(address.channelCode, 1)
		XCTAssertTrue(address.sbjStructuralEquals(address.apply(channel: PropertyChannel.control)))
		XCTAssertFalse(address.sbjStructuralEquals(address.apply(channel: PropertyChannel.feedback)))
	}

	func testConnectionCaseNomenclatureMatchesExistingPresentation() throws {
		XCTAssertEqual(ConnectionState.sbjCaseNomenclature(for: "connected"), ConnectionState.connected.stateNomenclature)
		XCTAssertEqual(ConnectionProgress.sbjCaseNomenclature(for: "configuring"), ConnectionProgress.configuring.valueNomenclature)
		XCTAssertEqual(ConnectionError.Reason.sbjCaseNomenclature(for: "connectionLost"), ConnectionError.Reason.connectionLost.valueNomenclature)
		XCTAssertEqual(BLERadioState.sbjCaseNomenclature(for: "ready"), BLERadioState.ready.valueNomenclature)
		let diagnostic = try XCTUnwrap(ConnectionError.propertyMetadata(for: \.diagnostic))
		XCTAssertTrue(diagnostic.isPresentationExcluded)
		XCTAssertTrue(ConnectionState.connecting(.discovering).sbjStructuralEquals(.connecting(.discovering)))
		XCTAssertFalse(ConnectionState.connecting(.discovering).sbjStructuralEquals(.connecting(.configuring)))
	}
}
