import XCTest
import SwiftUI
@testable import SBJGauge

extension SBJGaugeTests {
	func testClockAtHalfPastNoon() throws {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
		let model = StandardModel(clock: Date(timeIntervalSince1970: 45_000), calendar: calendar)
		XCTAssertEqual(model.needle(2).angle.degrees, 15, accuracy: 0.000_001)
		XCTAssertEqual(model.needle(1).angle.degrees, 180, accuracy: 0.000_001)
		XCTAssertEqual(model[3], 12)
	}
}
