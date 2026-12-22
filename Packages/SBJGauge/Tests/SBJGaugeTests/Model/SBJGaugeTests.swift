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

	func testLargeAndNonFiniteValues() {
		let limit = Double.greatestFiniteMagnitude
		let range = -limit...limit
		XCTAssertEqual(range.norm(0), 0.5)
		XCTAssertEqual(range.value(0.5), 0)
		XCTAssertEqual((1.0...2.0).clamp(.nan), 1)
		XCTAssertEqual(Int(double: .infinity), Int.max)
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

	func testOpenEndBetweenTicks() {
		XCTAssertEqual(TickSequence<Int>(3, ends: .cycleOpenUpper, filter: { _, _ in true }).stride(0...10).map(\.element), [0, 3, 6, 9])
	}

	func testFilterDoesNotRemovePreviousTick() {
		let ticks = TickSequence<Int>(2, ends: .cycleOpenUpper) { value, _ in value != 10 && value != 4 }
		let marks = ticks.stride(0...10)
		XCTAssertEqual(marks.map(\.element), [0, 2, 6, 8])
		XCTAssertEqual(marks.map(\.offset), [0, 1, 3, 4])
	}

	func testOpenLowerIncludesUpper() {
		let marks = TickSequence<Int>(2, ends: .cycleOpenLower).stride(0...6)
		XCTAssertEqual(marks.map(\.element), [2, 4, 6])
	}

	func testDecimalEndpoints() {
		XCTAssertEqual(TickSequence<Double>(0.1, ends: .cycleOpenUpper, filter: { _, _ in true }).stride(0...0.3).count, 3)
		XCTAssertEqual(TickSequence<Double>(0.1, ends: .closed).stride(0...0.3).last?.element, 0.3)
	}

	func testOverflowAndWorkLimit() {
		let end = Int.max
		XCTAssertEqual(TickSequence<Int>(2, ends: .cycleOpenUpper, filter: { _, _ in true }).stride((end - 1)...end).count, 1)
		XCTAssertEqual(TickSequence<Int>(1, ends: .cycleOpenUpper, filter: { _, _ in true }).stride(0...end).count, 10_000)
	}
}
