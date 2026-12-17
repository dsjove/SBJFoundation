import Foundation
import XCTest
@testable import IoTVendors

final class CircuitCubePowerTests: XCTestCase {
	@MainActor
	func testMotorUsesSignedThreeDigitMagnitudeAndLowercasePort() {
		XCTAssertEqual(CircuitCube.powerCommand([.a: 0]), Data("+000a".utf8))
		XCTAssertEqual(CircuitCube.powerCommand([.a: -8]), Data("-008a".utf8))
		XCTAssertEqual(CircuitCube.powerCommand([.a: 512]), Data("+255a".utf8))
		XCTAssertEqual(CircuitCube.powerCommand([.a: -512]), Data("-255a".utf8))
	}

	@MainActor
	func testLightingGroupsBothPortsWithoutMotor() throws {
		for value: Int16 in [0, 127] {
			let bytes = try XCTUnwrap(CircuitCube.powerCommand([.b: value, .c: value]))
			let text = try XCTUnwrap(String(data: bytes, encoding: .ascii))
			let prefix = value == 0 ? "+000" : "+127"
			XCTAssertEqual(text.count, 10)
			XCTAssertEqual(Set([String(text.prefix(5)), String(text.suffix(5))]), Set([prefix + "b", prefix + "c"]))
		}
	}
}
