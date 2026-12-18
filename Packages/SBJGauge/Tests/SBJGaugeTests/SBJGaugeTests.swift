import XCTest
import SwiftUI
@testable import SBJGauge

final class SBJGaugeTests: XCTestCase {
	func testClosedClamp() {
		let range = 0.0...10.0

		XCTAssertEqual(range.clamp(-1), 0)
		XCTAssertEqual(range.clamp(5), 5)
		XCTAssertEqual(range.clamp(11), 10)
	}

	func testNormalizationAndValueRoundTrip() {
		let range = -10.0...30.0

		XCTAssertEqual(range.norm(-10), 0, accuracy: 0.000_001)
		XCTAssertEqual(range.norm(10), 0.5, accuracy: 0.000_001)
		XCTAssertEqual(range.norm(30), 1, accuracy: 0.000_001)
		XCTAssertEqual(range.value(0.5), 10, accuracy: 0.000_001)
	}

	func testZeroWidthRangeIsStable() {
		let range = 5.0...5.0

		XCTAssertEqual(range.norm(5), 0)
		XCTAssertEqual(range.value(0.75), 5)
	}

	func testStandardModelClampsValues() {
		let model = StandardModel(values: [-2, 0.5, 3], range: 0.0...1.0)

		XCTAssertEqual(model.values, [0, 0.5, 1])
	}

	func testTickSequenceClosedEnds() {
		let ticks = TickSequence<Double>(2, ends: .closed)
		let values = ticks.stride(0...10).map(\.element)

		XCTAssertEqual(values, [0, 2, 4, 6, 8, 10])
	}

	func testTickSequenceOpenUpperDropsUpperEndpoint() {
		let ticks = TickSequence<Double>(2, ends: .cycleOpenUpper)
		let values = ticks.stride(0...10).map(\.element)

		XCTAssertEqual(values, [0, 2, 4, 6, 8])
	}

	func testTickSequenceDoesNotLoopForNonAdvancingIncrement() {
		let ticks = TickSequence<Double>(0, ends: .closed)
		let values = ticks.stride(0...10).map(\.element)

		XCTAssertEqual(values, [0])
	}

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

	func testAngleMapping() {
		var model = StandardModel(value: 50.0, range: 0...100)
		model.angles = .degrees(180)...(.degrees(360))

		XCTAssertEqual(model.angle(value: 50).degrees, 270, accuracy: 0.000_001)
		XCTAssertEqual(model.value(angle: .degrees(270)), 50, accuracy: 0.000_001)
	}
}

extension SBJGaugeTests {
	func testOpenEndBetweenTicks() {
		XCTAssertEqual(TickSequence<Int>(3).stride(0...10).map(\.element), [0, 3, 6, 9])
	}

	func testFilterDoesNotRemovePreviousTick() {
		let ticks = TickSequence<Int>(2) { value, _ in value != 10 && value != 4 }
		let marks = ticks.stride(0...10)
		XCTAssertEqual(marks.map(\.element), [0, 2, 6, 8])
		XCTAssertEqual(marks.map(\.offset), [0, 1, 3, 4])
	}

	func testOpenLowerIncludesUpper() {
		let marks = TickSequence<Int>(2, ends: .cycleOpenLower).stride(0...6)
		XCTAssertEqual(marks.map(\.element), [2, 4, 6])
	}

	func testDecimalEndpoints() {
		XCTAssertEqual(TickSequence<Double>(0.1).stride(0...0.3).count, 3)
		XCTAssertEqual(TickSequence<Double>(0.1, ends: .closed).stride(0...0.3).last?.element, 0.3)
	}

	func testOverflowAndWorkLimit() {
		let end = Int.max
		XCTAssertEqual(TickSequence<Int>(2).stride((end - 1)...end).count, 1)
		XCTAssertEqual(TickSequence<Int>(1).stride(0...end).count, 10_000)
	}

	func testClockAtHalfPastNoon() throws {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
		let model = StandardModel(clock: Date(timeIntervalSince1970: 45_000), calendar: calendar)
		XCTAssertEqual(model.needle(2).angle.degrees, 15, accuracy: 0.000_001)
		XCTAssertEqual(model.needle(1).angle.degrees, 180, accuracy: 0.000_001)
		XCTAssertEqual(model[3], 12)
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

	func testPowerIdleLimits() {
		XCTAssertEqual(StandardModel(power: 0, idle: -1).spans[0].range, 0...0)
		XCTAssertEqual(StandardModel(power: 0, idle: 4).spans[0].range, -100...100)
	}

	func testLastMatchingSpanWins() {
		var model = StandardModel(value: 1, range: 0...4)
		model.spans = [.init(0...3), .init(2...4)]
		XCTAssertEqual(model.span(for: 2)?.offset, 1)
		XCTAssertNil(model.span(for: 5))
	}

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

	func testLargeAndNonFiniteValues() {
		let limit = Double.greatestFiniteMagnitude
		let range = -limit...limit
		XCTAssertEqual(range.norm(0), 0.5)
		XCTAssertEqual(range.value(0.5), 0)
		XCTAssertEqual((1.0...2.0).clamp(.nan), 1)
		XCTAssertEqual(Int(double: .infinity), Int.max)
	}
}
