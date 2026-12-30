import XCTest
import IoTByJove
import IoTVendors
import SBJStructure

@MainActor
final class JoveRegisterTests: XCTestCase {
	func testFeedbackDoesNotEchoOrAcceptTrailingData() {
		let device = RegisterDevice()
		let motor = JoveMotor(device: device)
		let address = motor.power.feedbackAddress
		XCTAssertEqual(address.pack(), Data([2, 2, 0, 2]))
		XCTAssertEqual(motor.calibration.controlAddress?.pack(), Data([2, 1, 0, 0]))
		device.emit(Data([129]), on: address)
		device.emit(Data([1, 0]), on: address)
		device.emit(Data(), on: address)
		XCTAssertEqual(motor.power.reported, -127)
		XCTAssertTrue(device.sent.isEmpty)
		motor.power.send(0) { _ in }
		motor.power.send(0) { _ in }
		XCTAssertEqual(device.sent.map(\.data), [Data([0]), Data([0])])
		XCTAssertEqual(device.sent.first?.characteristic.pack(), Data([2, 2, 0, 1]))
		XCTAssertEqual(motor.power.reported, -127)
		motor.invalidate()
		device.emit(Data([8]), on: address)
		XCTAssertNil(motor.power.reported)
		var rejected = false
		motor.power.send(1) { if case .notSent(.disconnected) = $0 { rejected = true } }
		XCTAssertTrue(rejected)
		XCTAssertEqual(device.sent.count, 2)
	}

	func testStructuralInspectionUsesLiveFeedbackWithoutWriting() throws {
		let device = RegisterDevice()
		let motor = JoveMotor(device: device)
		XCTAssertFalse((motor as Any) is any SBJStructuralComparable)
		XCTAssertFalse((motor.power as Any) is any SBJStructuralComparable)
		XCTAssertFalse(motor.power.hasContent)
		XCTAssertFalse(motor.hasContent)
		XCTAssertTrue((motor.power as Any) is any SBJInvariantCheckable)
		let field = try XCTUnwrap(JoveRegister<Int8>.propertyMetadata(for: \.reported))
		XCTAssertEqual(field.info?.summary, "Last completely decoded feedback payload; absent until received.")
		XCTAssertEqual(JoveMotor.propertyMetadata(for: \.power)?.info?.title, "Motor power")
		XCTAssertEqual(field.access, .readOnly)
		XCTAssertNil(field.value(in: motor.power) as? Int8)
		XCTAssertEqual(motor.power.feedbackOrigin, .unavailable)

		device.emit(Data([129]), on: motor.power.feedbackAddress)
		XCTAssertEqual(field.value(in: motor.power) as? Int8, -127)
		XCTAssertTrue(motor.power.hasContent)
		XCTAssertTrue(motor.hasContent)
		XCTAssertEqual(motor.power.feedbackOrigin, .received)
		XCTAssertTrue(device.sent.isEmpty)
		motor.invalidate()
		XCTAssertFalse(motor.power.hasContent)
		XCTAssertEqual(motor.power.feedbackOrigin, .unavailable)
		XCTAssertTrue(device.sent.isEmpty)
	}

	func testLightingAndReadOnlySensor() {
		let device = RegisterDevice()
		let sensor = DeviceAddress(
			component: JoveComponent.lights,
			category: JoveCategory.sensed,
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback
		)
		device.setRead(Data([200]), for: sensor)
		let lights = JoveLighting(device: device)
		XCTAssertEqual(lights.sensed.reported, 200)
		XCTAssertEqual(lights.sensed.feedbackAddress.pack(), Data([3, 4, 0, 2]))
		var rejected = false
		lights.sensed.send(1) { if case .notSent(.unsupported) = $0 { rejected = true } }
		XCTAssertTrue(rejected)
		lights.power.send(255) { _ in }
		lights.calibration.send(128) { _ in }
		XCTAssertEqual(device.sent.map { $0.characteristic.pack() }, [Data([3, 2, 0, 1]), Data([3, 1, 0, 0])])
		XCTAssertEqual(device.sent.map(\.data), [Data([255]), Data([128])])
	}

	func testDisplayFeedbackAndExplicitDraftSendAreIndependent() {
		let device = RegisterDevice()
		let display = ArduinoDisplay(device: device)
		var reported = ArduinoR4Matrix()
		reported[3, 4] = true
		device.emit(reported.pack(), on: display.frame.feedbackAddress)
		XCTAssertEqual(display.frame.reported, reported)
		XCTAssertTrue(device.sent.isEmpty)

		var draft = reported
		draft.fill(.toggle)
		XCTAssertEqual(display.frame.reported, reported)
		XCTAssertTrue(device.sent.isEmpty)

		XCTAssertThrowsError(try display.precheck(\ArduinoDisplay.control, setting: draft, at: .root))
		XCTAssertTrue(device.sent.isEmpty)
		display.request(draft) { _ in }
		XCTAssertEqual(device.sent.map(\.data), [draft.pack()])
		XCTAssertEqual(display.requested, draft)
		XCTAssertEqual(display.frame.reported, reported)
		XCTAssertNotNil(display.delivery)
		device.emit(draft.pack(), on: display.frame.feedbackAddress)
		XCTAssertEqual(display.frame.reported, draft)
	}

	func testDisplayControlSendsOnceWhenWritable() throws {
		let device = RegisterDevice()
		let display = ArduinoDisplay(device: device)
		let reported = ArduinoR4Matrix()
		device.emit(reported.pack(), on: display.frame.feedbackAddress)
		var draft = reported
		draft[0, 0] = true
		device.acceptsWrites = true
		try display.precheck(\ArduinoDisplay.control, setting: draft, at: .root)
		display.control = draft
		XCTAssertEqual(device.sent.map(\.data), [draft.pack()])
		XCTAssertEqual(display.requested, draft)
		XCTAssertEqual(display.frame.reported, reported)
		XCTAssertNotNil(display.delivery)
		device.acceptsWrites = false
		display.control = reported
		XCTAssertEqual(device.sent.count, 1)
	}

	func testMatrixWireOrderAndShortFrame() {
		let device = RegisterDevice()
		let display = ArduinoDisplay(device: device)
		var frame = ArduinoR4Matrix()
		frame[0, 0] = true
		frame[7, 11] = true
		display.frame.send(frame) { _ in }
		XCTAssertEqual(device.sent.first?.characteristic.pack(), Data([7, 2, 0, 0]))
		XCTAssertEqual(device.sent.first?.data, Data([0, 0, 0, 128, 0, 0, 0, 0, 1, 0, 0, 0]))
		var cursor = 1
		XCTAssertThrowsError(try ArduinoR4Matrix(unpack: frame.pack(), &cursor))
		XCTAssertEqual(cursor, 1)
		frame.scroll(true, Int.min, false)
		XCTAssertEqual(frame, ArduinoR4Matrix())
	}
}
