import XCTest
import IoTByJove
import IoTFacilities

@MainActor
final class PowerChannelTests: XCTestCase {
	func testLateCompletionsCannotOverwriteANewerCommand() throws {
		var completions: [PowerChannel<BLEUARTOutcome>.Completion] = []
		let channel = PowerChannel<BLEUARTOutcome>(
			nomenclature: .init(title: "Drive"),
			role: .motor(idlePercent: 25),
			allowsCalibration: false,
			available: { true },
			feedback: { nil }
		) { _, completion in completions.append(completion) }
		channel.control = 80
		channel.control = 0
		XCTAssertEqual(channel.delivery, .pending)
		let last = try XCTUnwrap(completions.last)
		let first = try XCTUnwrap(completions.first)
		last(.acknowledged)
		first(.replaced)
		XCTAssertEqual(channel.delivery, .completed(.acknowledged))
		XCTAssertNil(channel.feedback)
		channel.control = 35
		let pending = try XCTUnwrap(completions.last)
		channel.reset()
		pending(.timedOut)
		XCTAssertEqual(channel.delivery, .idle)
		XCTAssertEqual(channel.control, 0)
	}

	func testLimitsAndIndependentFeedback() {
		var sent: [Double] = []
		let channel = PowerChannel<Bool>(
			nomenclature: .init(title: "Light"),
			role: .lighting,
			allowsCalibration: false,
			available: { true },
			feedback: { 37 }
		) { value, done in
			sent.append(value)
			done(true)
		}
		XCTAssertFalse(channel.request(.nan))
		XCTAssertFalse(channel.request(.infinity))
		channel.control = -1
		channel.control = 200
		XCTAssertEqual(sent, [0, 100])
		XCTAssertEqual(channel.control, 100)
		XCTAssertEqual(channel.feedback, 37)
	}

	func testBatteryInvalidationDiscardsDelayedReading() async {
		let battery = BatteryMonitor { 3.8 }
		await battery.refresh()
		XCTAssertEqual(battery.state, .voltage(3.8))
		XCTAssertEqual(battery.successfulReads, 1)
		XCTAssertEqual(battery.lastVoltage, 3.8)
		await battery.refresh()
		XCTAssertEqual(battery.successfulReads, 2)
		battery.reset()
		XCTAssertEqual(battery.successfulReads, 0)
		XCTAssertNil(battery.lastVoltage)
		var continuation: CheckedContinuation<Double?, Never>?
		let delayed = BatteryMonitor {
			await withCheckedContinuation { continuation = $0 }
		}
		let task = Task { @MainActor in await delayed.refresh() }
		while continuation == nil { await Task.yield() }
		delayed.reset()
		continuation?.resume(returning: 4.2)
		await task.value
		XCTAssertEqual(delayed.state, .unknown)
		XCTAssertEqual(delayed.successfulReads, 0)
		XCTAssertNil(delayed.lastVoltage)
		let missing = BatteryMonitor { nil }
		await missing.refresh()
		XCTAssertEqual(missing.state, .unavailable)
		XCTAssertEqual(missing.successfulReads, 0)
	}
}
