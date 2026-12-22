import XCTest
import IoTByJove
import IoTFacilities
import SBJStructure

@MainActor
final class PowerChannelTests: XCTestCase {
	func testStructuralCollectionUsesExistingOutputName() {
		let channel = PowerChannel<BLEUARTOutcome>(
			nomenclature: .init(title: "Motor"),
			role: .lighting,
			allowsCalibration: false,
			available: { false },
			feedback: { nil },
			send: { _, _ in XCTFail("Naming must not submit a request") }
		)
		XCTAssertEqual(SBJCollectionItemIdentification.arrayTitle(for: channel, index: 0), channel.nomenclature.title)
	}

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

	func testStructuralInspectionDoesNotExposeASecondCommandPath() throws {
		var commands: [Double] = []
		let channel = PowerChannel<Bool>(
			nomenclature: .init(title: "Drive"),
			role: .motor(idlePercent: 20),
			allowsCalibration: true,
			available: { true },
			feedback: { 15 }
		) { percent, done in
			commands.append(percent)
			done(true)
		}
		let properties = PowerChannel<Bool>.sbjProperties
		let requested = try XCTUnwrap(properties.first { $0.sourceName == "requested" })
		XCTAssertEqual(requested.access, .readOnly)
		XCTAssertFalse(properties.contains { $0.sourceName == "control" })
		XCTAssertEqual(
			PowerChannel<Bool>.propertyNomenclature(for: \.requested)?.title,
			OutputStatus.requestedPercentNomenclature.title
		)
		let operation = try XCTUnwrap(PowerChannel<Bool>.sbjMethods.first { $0.definition.sourceName == "request" })
		XCTAssertEqual(operation.definition.effect, .externalCommand)
		XCTAssertFalse(PowerChannel<Bool>.sbjMethods.contains { $0.definition.sourceName == "setIdlePercent" })
		XCTAssertTrue(commands.isEmpty)
		XCTAssertThrowsError(try operation.invokingIsolated(
			on: channel, arguments: [50.0], isolation: .init { $0 }
		))
		XCTAssertTrue(commands.isEmpty)
		XCTAssertTrue(channel.request(50))
		XCTAssertEqual(commands, [50])
		let revision = channel.requestRevision
		XCTAssertTrue(channel.request(50))
		XCTAssertGreaterThan(channel.requestRevision, revision)
		XCTAssertEqual(commands, [50, 50])
		XCTAssertEqual(channel.feedback, 15)
	}

	func testBatteryInvalidationDiscardsDelayedReading() async {
		let battery = BatteryMonitor { 3.8 }
		XCTAssertFalse(battery.hasContent)
		await battery.refresh()
		XCTAssertTrue(battery.hasContent)
		XCTAssertEqual(battery.state, .voltage(3.8))
		XCTAssertEqual(battery.successfulReads, 1)
		XCTAssertEqual(battery.lastVoltage, 3.8)
		await battery.refresh()
		XCTAssertEqual(battery.successfulReads, 2)
		battery.reset()
		XCTAssertFalse(battery.hasContent)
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
