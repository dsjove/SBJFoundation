import Foundation
import XCTest
import Observation
import IoTByJove
import IoTVendors
import SBJStructure
@testable import IoTFacilities

@MainActor
@Observable
private final class CubeScanner: DeviceScanner {
	var scanning = false
	var devices: [BLEDevice] = []
}

/// Mutable test admission state owned by the same actor as the power channel.
@MainActor
private final class TestAvailability {
	var value = true
}

@MainActor
final class CircuitCubeCompositionTests: XCTestCase {
	private let motor = CircuitCubeOutput("motor", title: "Motor", role: .motor(idlePercent: 25), ports: [.a])
	private let lights = CircuitCubeOutput("lighting", title: "Lights", role: .lighting, ports: [.b, .c])

	/// The installed output's logical name is the canonical collection key,
	/// independent of which physical ports the wiring controls.
	func testLogicalOutputNomenclatureDoesNotIncludePortLabels() throws {
		let wiring = try CircuitCubeWiring([motor, lights])
		let channels = wiring.channels(available: { true }) { _, _, _ in
			XCTFail("Inspecting output nomenclature must not send a command")
		}
		XCTAssertEqual(channels.map(\.name), ["Motor", "Lights"])
		XCTAssertEqual(channels.enumerated().map { index, channel in
			SBJCollectionItemIdentification.arrayTitle(for: channel, index: index)
		}, ["Motor", "Lights"])
		XCTAssertEqual(channels.first?.nomenclature.summary, "Controls port A.")
		XCTAssertEqual(channels.last?.nomenclature.summary, "Controls ports B + C. Lights change together.")

		let remapped = CircuitCubeOutput("motor", title: "Motor", role: .motor(idlePercent: 25), ports: [.c])
		let remappedChannels = try CircuitCubeWiring([remapped]).channels(available: { true }) { _, _, _ in
			XCTFail("Inspecting output nomenclature must not send a command")
		}
		let channel = try XCTUnwrap(remappedChannels.first)
		XCTAssertEqual(SBJCollectionItemIdentification.arrayTitle(for: channel, index: 0), "Motor")
		XCTAssertEqual(channel.nomenclature.summary, "Controls port C.")
	}

	func testOriginalWiringAndRepeatedStops() throws {
		let wiring = try CircuitCubeWiring([motor, lights])
		var keys: [String] = []
		var packets: [[CircuitCube.Port: Int16]] = []
		let channels = wiring.channels(available: { true }) { values, key, complete in
			keys.append(key)
			packets.append(values)
			complete(.sent)
		}
		let drive = try XCTUnwrap(channels.first)
		let lamps = try XCTUnwrap(channels.last)
		drive.control = 24
		XCTAssertEqual(drive.control, 24)
		drive.control = 25
		drive.control = -25
		lamps.control = 50
		for _ in 0..<2 {
			for channel in channels { channel.control = 0 }
		}
		XCTAssertEqual(keys, ["motor", "motor", "motor", "lighting", "motor", "lighting", "motor", "lighting"])
		XCTAssertEqual(packets, [
			[.a: 0], [.a: 63], [.a: -63], [.b: 127, .c: 127],
			[.a: 0], [.b: 0, .c: 0], [.a: 0], [.b: 0, .c: 0]
		])
		XCTAssertNil(drive.feedback)
		XCTAssertEqual(lamps.delivery, .completed(.sent))
	}

	func testCoordinatedDriveUsesOneCommand() throws {
		let drive = CircuitCubeOutput(
			"drive",
			title: "Drive",
			role: .motor(idlePercent: 0),
			ports: [.a, .b],
			inverted: [.b]
		)
		let wiring = try CircuitCubeWiring([drive])
		var packets: [[CircuitCube.Port: Int16]] = []
		let channels = wiring.channels(available: { true }) { values, _, _ in packets.append(values) }
		let channel = try XCTUnwrap(channels.first)
		channel.control = -100
		XCTAssertEqual(packets, [[.a: -255, .b: 255]])
	}

	func testIndependentMotorsAndUnusedPorts() throws {
		let second = CircuitCubeOutput("right", title: "Right", role: .motor(idlePercent: 10), ports: [.b])
		var packets: [[CircuitCube.Port: Int16]] = []
		let wiring = try CircuitCubeWiring([motor, second])
		let channels = wiring.channels(available: { true }) { values, _, _ in packets.append(values) }
		channels.first?.control = 10
		channels.last?.control = 10
		XCTAssertEqual(packets, [[.a: 0], [.b: 25]])
		XCTAssertTrue(try CircuitCubeWiring([]).outputs.isEmpty)
	}

	func testInvalidLayoutsRejectedBeforeUse() {
		XCTAssertThrowsError(try CircuitCubeWiring([motor, lights, motor]))
		XCTAssertThrowsError(try CircuitCubeWiring([motor, .init("x", title: "X", role: .lighting, ports: [.a])]))
		XCTAssertThrowsError(try CircuitCubeWiring([.init("x", title: "X", role: .lighting, ports: [])]))
		XCTAssertThrowsError(try CircuitCubeWiring([.init("x", title: "X", role: .lighting, ports: [.a, .a])]))
		XCTAssertThrowsError(try CircuitCubeWiring([.init("x", title: "X", role: .lighting, ports: [.b], inverted: [.b])]))
		XCTAssertThrowsError(try CircuitCubeWiring([.init("x", title: "X", role: .motor(idlePercent: .nan), ports: [.a])]))
	}

	func testManualSelectionAndReconnection() async throws {
		let device = BLEDevice(preview: "Cube")
		let scanner = CubeScanner()
		scanner.devices = [device]
		let repository = FacilityRepository()
		let wiring = try CircuitCubeWiring([lights])
		repository.addScanner(scanner) { [CircuitCubeFacility(device: $0, wiring: wiring, locations: nil)] }
		let entry = try XCTUnwrap(repository.facilities.first)
		let facility = try XCTUnwrap(entry.facility as? CircuitCubeFacility)
		XCTAssertNil(facility.session)
		entry.connect()
		let first = try XCTUnwrap(facility.session)
		let previous = try XCTUnwrap(first.outputs.first)
		XCTAssertFalse(previous.request(40))
		device.updatePreviewConnection(.connected)
		XCTAssertTrue(previous.isAvailable)
		entry.disconnect()
		device.updatePreviewConnection(.disconnected(nil))
		entry.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertFalse(previous.request(60))
		XCTAssertFalse(facility.session === first)
		XCTAssertEqual(facility.session?.outputs.first?.control, 0)
		let active = try XCTUnwrap(facility.session)
		let activeLights = try XCTUnwrap(active.outputs.first)
		XCTAssertTrue(activeLights.request(60))
		let shutdown = try XCTUnwrap(active.beginShutdown())
		XCTAssertEqual(activeLights.control, 0)
		XCTAssertFalse(activeLights.request(40))
		XCTAssertNil(active.beginShutdown())
		repository.shutdown()
		let result = await shutdown.value
		XCTAssertFalse(result)
	}
}

extension CircuitCubeCompositionTests {
	func testReviewExpiresAcrossChangesAndReconnect() throws {
		let device = BLEDevice(preview: "Cube")
		let scanner = CubeScanner()
		scanner.devices = [device]
		let repository = FacilityRepository()
		let wiring = try CircuitCubeWiring([motor])
		repository.addScanner(scanner) { [CircuitCubeFacility(device: $0, wiring: wiring, locations: nil)] }
		let entry = try XCTUnwrap(repository.facilities.first)
		let facility = try XCTUnwrap(entry.facility as? CircuitCubeFacility)
		entry.connect()
		device.updatePreviewConnection(.connected)
		let session = try XCTUnwrap(facility.session)
		let drive = try XCTUnwrap(session.outputs.first)
		let initial = try XCTUnwrap(session.review)
		drive.control = 50
		drive.control = 0
		XCTAssertFalse(session.requestStop(matching: initial))
		drive.control = 75
		let proposal = try XCTUnwrap(session.review)
		XCTAssertTrue(session.requestStop(matching: proposal))
		XCTAssertEqual(drive.control, 0)
		XCTAssertFalse(session.requestStop(matching: proposal))
		let old = try XCTUnwrap(session.review)
		entry.disconnect()
		device.updatePreviewConnection(.disconnected(nil))
		entry.connect()
		device.updatePreviewConnection(.connected)
		let next = try XCTUnwrap(facility.session)
		XCTAssertNil(session.review)
		XCTAssertFalse(next.requestStop(matching: old))
		repository.shutdown()
	}
}

extension CircuitCubeCompositionTests {
	func testIdleCalibrationReappliesActiveRequestAndPreservesPendingZero() throws {
		var sent: [Int16] = []
		var keys: [String] = []
		var completions: [PowerChannel<BLEUARTOutcome>.Completion] = []
		let available = TestAvailability()
		let outputs = try CircuitCubeWiring([motor, lights]).channels(available: { available.value }) { values, key, done in
			if let power = values[.a] { sent.append(power) }
			keys.append(key)
			completions.append(done)
		}
		let drive = try XCTUnwrap(outputs.first)
		let lamp = try XCTUnwrap(outputs.last)
		XCTAssertFalse(lamp.setIdlePercent(10))
		XCTAssertFalse(drive.setIdlePercent(.nan))
		XCTAssertFalse(drive.setIdlePercent(101))
		drive.control = 20
		let old = try XCTUnwrap(completions.last)
		XCTAssertTrue(drive.setIdlePercent(10))
		XCTAssertEqual(drive.control, 20)
		XCTAssertEqual(sent, [0, 51])
		old(.replaced)
		XCTAssertEqual(drive.delivery, .pending)
		XCTAssertTrue(drive.setIdlePercent(30))
		XCTAssertEqual(sent, [0, 51, 0])
		drive.control = -25
		XCTAssertTrue(drive.setIdlePercent(25))
		XCTAssertEqual(sent, [0, 51, 0, 0, -63])
		XCTAssertEqual(drive.control, -25)
		drive.control = 0
		let revision = drive.requestRevision
		XCTAssertTrue(drive.setIdlePercent(20))
		XCTAssertNotEqual(drive.requestRevision, revision)
		XCTAssertEqual(sent, [0, 51, 0, 0, -63, 0])
		completions.last?(.acknowledged)
		XCTAssertEqual(drive.delivery, .completed(.acknowledged))
		XCTAssertEqual(OutputStatus(drive).idlePercent, 20)
		XCTAssertTrue(keys.allSatisfy { $0 == "motor" })
		available.value = false
		XCTAssertFalse(drive.setIdlePercent(10))
		XCTAssertEqual(drive.role.idlePercent, 20)
	}

	func testSystemReportIncludesUnselectedAndRejectsStaleStop() throws {
		let scanner = CubeScanner()
		scanner.devices = [BLEDevice(preview: "Alpha"), BLEDevice(preview: "Beta")]
		let repository = FacilityRepository()
		let system = FacilitySystem(repository: repository, locations: RFIDLocations(), radio: { "" }, disclose: { _ in false })
		let wiring = try CircuitCubeWiring([motor])
		repository.addScanner(scanner) { [CircuitCubeFacility(device: $0, wiring: wiring, locations: nil)] }
		let initial = system.report()
		XCTAssertEqual(initial.status.devices.count, 2)
		XCTAssertFalse(system.requestAllOff(matching: initial))
		for entry in repository.facilities {
			entry.connect()
			let cube = try XCTUnwrap(entry.facility as? CircuitCubeFacility)
			cube.device.updatePreviewConnection(.connected)
			cube.session?.outputs.first?.control = 60
		}
		let entries = repository.facilities
		let entry = try XCTUnwrap(entries.first)
		let report = system.report(selected: entry.id)
		XCTAssertEqual(report.status.stopTargets.count, 2)
		XCTAssertEqual(report.status.devices.filter(\.selected).count, 1)
		XCTAssertFalse(system.requestAllOff(matching: report))
		let drives = entries.compactMap { ($0.facility as? CircuitCubeFacility)?.session?.outputs.first }
		XCTAssertEqual(drives.map(\.control), [60, 60])
		drives.first?.control = 70
		drives.first?.control = 60
		XCTAssertFalse(system.requestAllOff(matching: report, selected: entry.id))
		let fresh = system.report()
		XCTAssertTrue(system.requestAllOff(matching: fresh))
		XCTAssertEqual(drives.map(\.control), [0, 0])
		XCTAssertFalse(system.requestAllOff(matching: fresh))
		repository.shutdown()
		XCTAssertTrue(system.report().status.devices.isEmpty)
	}
}
