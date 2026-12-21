import XCTest
import SBJStructure
@testable import IoTByJove

@MainActor
final class BLEPropertyTests: XCTestCase {
	func testControlUsesStableSerializationAndFeedbackUnpacks() {
		let broadcaster = TestBroadcaster()
		let characteristic = DeviceAddress(
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback
		)
		var property = BLEProperty(
			broadcaster: broadcaster,
			characteristic: characteristic,
			transformer: IdentityTransformer<UInt16>(),
			defaultValue: 0
		)

		let original = property
		let field = BLEProperty<IdentityTransformer<UInt16>>.propertyMetadata(for: \.control)
		let writable = field?.mutableProperty()
		XCTAssertEqual(writable?.setValue(UInt16(0x1234), in: &property), true)
		XCTAssertTrue(property === original)
		XCTAssertEqual(BLEProperty<IdentityTransformer<UInt16>>.propertyMetadata(for: \.feedback)?.access, .readOnly)
		XCTAssertEqual(broadcaster.sent.last?.data, Data([0x34, 0x12]))

		broadcaster.emit(Data([0xCD, 0xAB]), on: characteristic)
		XCTAssertEqual(property.feedback, 0xABCD)
	}

	func testInitialReadSeedsFeedback() {
		let broadcaster = TestBroadcaster()
		let characteristic = DeviceAddress(
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback
		)
		broadcaster.setRead(Data([0x78, 0x56]), for: characteristic)

		let property = BLEProperty(
			broadcaster: broadcaster,
			characteristic: characteristic,
			transformer: IdentityTransformer<UInt16>(),
			defaultValue: 0
		)

		XCTAssertEqual(property.feedback, 0x5678)
	}
}
