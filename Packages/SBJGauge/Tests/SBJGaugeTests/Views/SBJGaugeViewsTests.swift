import XCTest
import SwiftUI
@testable import SBJGauge

extension SBJGaugeTests {
	func testScrubbingEndpointsAndSteps() {
		let scale = ScrubScale(range: -1...1, increment: 0.6)
		XCTAssertEqual(scale.value(at: -0.2), -1)
		XCTAssertEqual(scale.value(at: 0.5), 0.2, accuracy: 0.000_001)
		XCTAssertEqual(scale.value(at: 1), 1)
		XCTAssertEqual(scale.value(at: 2), 1)
	}

	func testContinuousAndFixedScrubRanges() {
		XCTAssertEqual(ScrubScale(range: 10...30, increment: 0).value(at: 0.25), 15)
		XCTAssertEqual(ScrubScale(range: 5...5, increment: nil).value(at: 0.75), 5)
	}
}
