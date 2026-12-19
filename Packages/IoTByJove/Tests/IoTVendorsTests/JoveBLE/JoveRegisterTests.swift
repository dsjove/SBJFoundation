import XCTest
import IoTByJove
import IoTVendors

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

	func testLightingAndReadOnlySensor() {
		let device = RegisterDevice()
		let sensor = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.sensed,
			channel: PropertyChannel.feedback)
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
