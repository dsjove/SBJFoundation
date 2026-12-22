import XCTest
import SwiftUI
@testable import SBJGauge

extension SBJGaugeTests {
	func testStandardModelClampsValues() {
		let model = StandardModel(values: [-2, 0.5, 3], range: 0.0...1.0)

		XCTAssertEqual(model.values, [0, 0.5, 1])
	}

	func testAngleMapping() {
		var model = StandardModel(value: 50.0, range: 0...100)
		model.angles = .degrees(180)...(.degrees(360))

		XCTAssertEqual(model.angle(value: 50).degrees, 270, accuracy: 0.000_001)
		XCTAssertEqual(model.value(angle: .degrees(270)), 50, accuracy: 0.000_001)
	}

	func testDirectMutationAndRangeChanges() {
		var model = StandardModel(values: [], range: 1...5)
		XCTAssertEqual(model.value, 1)
		model.values = [-1, 7]
		XCTAssertEqual(model.values, [1, 5])
		model.range = 2...4
		XCTAssertEqual(model.values, [2, 4])
		model.clampStyle = .cycleOpenUpper
		XCTAssertEqual(model.values, [2, 2])
		model.values = []
		XCTAssertEqual(model.value, 2)
	}

	func testLastMatchingSpanWins() {
		var model = StandardModel(value: 1, range: 0...4)
		model.spans = [.init(0...3), .init(2...4)]
		XCTAssertEqual(model.span(for: 2)?.offset, 1)
		XCTAssertNil(model.span(for: 5))
	}
}
