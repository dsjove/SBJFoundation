import XCTest
import IoTByJove

@MainActor
final class ControlledPropertyTests: XCTestCase {
	private struct Level: Equatable {
		let value: Int
	}

	func testExplicitDefaultWithoutSerializationOrEmptyInitializer() {
		let initial = Level(value: 3)
		let property = TransformedProperty(
			sendControl: { $0 },
			transformer: IdentityTransformer<Level>(),
			defaultValue: initial
		)
		property.control = Level(value: 8)
		XCTAssertEqual(property.feedback, Level(value: 8))
		property.reset()
		XCTAssertEqual(property.control, initial)
		XCTAssertEqual(property.feedback, initial)
		XCTAssertNil(property.encodedControl)
		XCTAssertNil(property.encodedFeedback)
	}

	func testInitialFeedbackDoesNotEchoAndLaterFeedbackPreservesControl() {
		var sent: [Int8] = []
		let property = TransformedProperty(
			sendControl: { sent.append($0); return nil },
			transformer: ScaledTransformer<Int8>(10),
			defaultValue: 0
		)
		property.receiveFeedback(encodedValue: 5)
		XCTAssertEqual(property.control, 0.5)
		XCTAssertTrue(sent.isEmpty)
		property.control = 0.71
		property.control = 0.79
		property.receiveFeedback(encodedValue: -4)
		XCTAssertEqual(sent, [7])
		XCTAssertEqual(property.control, 0.79)
		XCTAssertEqual(property.feedback, -0.4)
	}

	func testFullWidthEndpointsAndTruncation() {
		XCTAssertEqual(ScaledTransformer<UInt64>(.max).encode(1), UInt64.max)
		XCTAssertEqual(ScaledTransformer<Int64>(.max).encode(-1), -Int64.max)
		XCTAssertEqual(ScaledTransformer<Int8>(127).encode(-0.5), -63)
	}
}
