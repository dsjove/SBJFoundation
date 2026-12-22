import XCTest
import SwiftUI
@testable import SBJGauge

extension SBJGaugeTests {
	func testPowerModel() {
		let model = StandardModel(power: -0.25, control: 0.5, idle: 0.1)

		XCTAssertEqual(model.range, -100...100)
		XCTAssertEqual(model.values[0], -25, accuracy: 0.000_001)
		XCTAssertEqual(model.values[1], 50, accuracy: 0.000_001)
		XCTAssertEqual(model.spans.count, 3)
		XCTAssertTrue(model.spans[0].contains(0))
		XCTAssertTrue(model.spans[1].contains(-50))
		XCTAssertTrue(model.spans[2].contains(50))
	}

	func testPowerIdleLimits() {
		XCTAssertEqual(StandardModel(power: 0, idle: -1).spans[0].range, 0...0)
		XCTAssertEqual(StandardModel(power: 0, idle: 4).spans[0].range, -100...100)
	}
}
