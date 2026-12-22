import Foundation
import Observation
import XCTest
import IoTByJove
@testable import IoTFacilities

@MainActor
@Observable
private final class Scanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}

@MainActor
private final class Fixture: StoppableFacility {
	let id: UUID
	let device: BLEDevice
	let connection: FacilityConnection
	let autoConnects: Bool
	var names: DeviceNames { device.names }
	private(set) var removals = 0
	private(set) var stops = 0

	func fullStop() { stops += 1 }

	let level = TransformedProperty(
		sendControl: { _ in nil },
		transformer: ScaledTransformer<Int8>(10),
		defaultValue: 0
	)

	init(
		_ device: BLEDevice,
		id: UUID? = nil,
		link: FacilityConnection? = nil,
		automatic: Bool = true
	) {
		self.device = device
		self.id = id ?? device.id
		autoConnects = automatic
		connection = link ?? FacilityConnection(
			state: { device.connectionState },
			connect: { device.connect() },
			disconnect: { device.disconnect() }
		)
	}

	func didRemove() {
		removals += 1
	}
}

@MainActor
final class FacilityRepositoryTests: XCTestCase {
	func testSingleFactoryAndScannerCoordination() {
		let first = Scanner()
		let second = Scanner()
		let repository = FacilityRepository { repo in
			repo.addScanner(first) { [Fixture($0)] }
			repo.setScanning(true)
			repo.addScanner(second) { [Fixture($0)] }
		}
		XCTAssertTrue(first.scanning && second.scanning)
		XCTAssertFalse(repository.addScanner(first) { _ in return [] })
		XCTAssertEqual(repository.scanners.count, 2)
		repository.setScanning(false)
		XCTAssertFalse(first.scanning || second.scanning)
		repository.shutdown()
		XCTAssertTrue(repository.scanners.isEmpty)
	}

	func testObservableChangesAndRemoval() async throws {
		let source = Scanner()
		let repository = FacilityRepository()
		repository.addScanner(source) { [Fixture($0)] }
		source.devices = [BLEDevice(preview: "Panel")]
		try await eventually { repository.facilities.count == 1 }
		let entry = try XCTUnwrap(repository.facilities.first)
		let fixture = try XCTUnwrap(entry.facility as? Fixture)
		source.devices = []
		try await eventually { repository.facilities.isEmpty }
		XCTAssertTrue(entry.isRemoved)
		XCTAssertEqual(fixture.removals, 1)
		entry.connect()
		XCTAssertFalse(entry.isActive)
	}

	func testSharedConnectionAndRepeatedSelection() throws {
		let source = Scanner()
		let device = BLEDevice(preview: "Bridge")
		source.devices = [device, device]
		var calls: [Bool] = []
		var state = ConnectionState.disconnected(nil)
		let link = FacilityConnection(
			state: { state },
			connect: { calls.append(true); state = .connecting(.initiating) },
			disconnect: { calls.append(false); state = .disconnected(nil) }
		)
		let repository = FacilityRepository()
		repository.addScanner(source) {
			[Fixture($0, link: link), Fixture($0, id: UUID(), link: link)]
		}
		let entries = repository.facilities
		XCTAssertEqual(Set(entries).count, 2)
		let first = try XCTUnwrap(entries.first)
		let second = try XCTUnwrap(entries.last)
		first.connect()
		XCTAssertEqual(calls, [true])
		state = .connected
		first.disconnect()
		first.disconnect()
		XCTAssertEqual(second.connectionState, .connected)
		XCTAssertEqual(calls, [true])
		repository.shutdown()
		repository.shutdown()
		XCTAssertEqual(calls, [true, false])
	}

	func testIndependentConnectionsRemainActiveDuringDiscoveryAndPeerDisconnect() throws {
		let source = Scanner()
		let first = BLEDevice(preview: "First")
		let second = BLEDevice(preview: "Second")
		source.devices = [first, second]
		let repository = FacilityRepository()
		repository.addScanner(source) { [Fixture($0, automatic: false)] }
		let a = try XCTUnwrap(repository.facilities.first(where: { $0.id.device == first.id }))
		let b = try XCTUnwrap(repository.facilities.first(where: { $0.id.device == second.id }))

		repository.setScanning(true)
		a.connect()
		first.updatePreviewConnection(.connected)
		b.connect()
		second.updatePreviewConnection(.connected)
		XCTAssertTrue(a.isActive && b.isActive && source.scanning)
		let retained = try XCTUnwrap(b.facility as? Fixture)
		retained.level.receiveFeedback(encodedValue: 5)

		repository.setScanning(false)
		a.disconnect()
		first.updatePreviewConnection(.disconnected(nil))
		repository.setScanning(true)
		repository.refresh()

		XCTAssertFalse(a.isActive)
		XCTAssertTrue(b.isActive && source.scanning)
		XCTAssertEqual(b.connectionState, .connected)
		XCTAssertTrue(repository.facilities.first(where: { $0.id == b.id }) === b)
		XCTAssertEqual(retained.level.feedback, 0.5)
	}

	func testManualConnectionFailureAndRetry() throws {
		var requests: [Bool] = []
		let device = BLEDevice(
			name: "Panel",
			deviceID: UUID(),
			service: BLEServiceIdentity(name: "Test"),
			makeConnection: { requests.append($0) }
		)
		let source = Scanner()
		source.devices = [device]
		let repository = FacilityRepository()
		repository.addScanner(source) { [Fixture($0, automatic: false)] }
		let entry = try XCTUnwrap(repository.facilities.first)
		XCTAssertTrue(requests.isEmpty)
		entry.connect()
		entry.connect()
		XCTAssertEqual(entry.connectionState, .connecting(.initiating))
		let failure = ConnectionError(.timedOut, progress: .discovering)
		device.updatePreviewConnection(.disconnected(failure))
		XCTAssertEqual(entry.connectionState, .disconnected(failure))
		repository.refresh()
		XCTAssertEqual(requests, [true])
		entry.connect()
		XCTAssertEqual(requests, [true, true])
		device.updatePreviewConnection(.connected)
		repository.removeScanner(source)
		XCTAssertEqual(requests, [true, true, false])
	}

	func testRenameAndRescanPreserveIndependentFeedback() throws {
		let source = Scanner()
		let a = BLEDevice(preview: "Alpha")
		let b = BLEDevice(preview: "Beta")
		source.devices = [a, b]
		let repository = FacilityRepository()
		repository.addScanner(source) { [Fixture($0)] }
		let original = try XCTUnwrap(repository.facilities.first)
		let fixture = try XCTUnwrap(original.facility as? Fixture)
		fixture.level.receiveFeedback(encodedValue: 5)
		XCTAssertEqual(fixture.level.control, 0.5)
		fixture.level.control = 0.79
		fixture.level.receiveFeedback(encodedValue: -4)
		a.name = "Zulu\r\n"
		XCTAssertEqual(repository.facilities.map(\.name), ["Beta", "Zulu"])
		source.devices = [b, a]
		repository.refresh()
		XCTAssertTrue(repository.facilities.last === original)
		XCTAssertEqual(fixture.level.control, 0.79)
		XCTAssertEqual(fixture.level.feedback, -0.4)
		XCTAssertEqual(fixture.level.encodedControl, 7)
	}

	func testReplacementKeepsLogicalIDAndInvalidatesStaleHandle() throws {
		let source = Scanner()
		let old = BLEDevice(preview: "Original")
		source.devices = [old]
		let repository = FacilityRepository()
		repository.addScanner(source) { [Fixture($0)] }
		let stale = try XCTUnwrap(repository.facilities.first)
		source.devices = [BLEDevice(
			name: "Replacement",
			deviceID: old.id,
			service: old.service,
			makeConnection: { _ in }
		)]
		repository.refresh()
		let current = try XCTUnwrap(repository.facilities.first)
		XCTAssertEqual(stale.id, current.id)
		XCTAssertFalse(stale === current)
		XCTAssertTrue(stale.isRemoved)
		stale.disconnect()
		XCTAssertTrue(current.isActive)
		XCTAssertEqual(current.name, "Replacement")
	}

	func testScannerIsolationAndIndirectOwnership() throws {
		let first = Scanner()
		let second = Scanner()
		let device = BLEDevice(preview: "Indirect")
		first.devices = [device]
		second.devices = [device]
		let link = FacilityConnection(observing: { .connected })
		let repository = FacilityRepository()
		for source in [first, second] {
			repository.addScanner(source) { [Fixture($0, link: link)] }
		}
		XCTAssertEqual(Set(repository.facilities).count, 2)
		repository.removeScanner(first)
		XCTAssertEqual(repository.facilities.count, 1)
		let remaining = try XCTUnwrap(repository.facilities.first)
		remaining.disconnect()
		XCTAssertEqual(remaining.connectionState, .connected)
		XCTAssertFalse(remaining.isActive)
	}

	func testPendingObservationCannotReviveRemovedSource() async {
		let source = Scanner()
		let repository = FacilityRepository()
		var calls = 0
		repository.addScanner(source) { _ in
			calls += 1
			return []
		}
		source.devices = [BLEDevice(preview: "Gone")]
		repository.removeScanner(source)
		await Task.yield()
		XCTAssertEqual(calls, 0)
		XCTAssertTrue(repository.facilities.isEmpty)
	}

	func testCatalogDerivesServicesAndResolvesInOrder() {
		let a = BLEServiceIdentity(name: "Service A")
		let alias = BLEServiceIdentity(identifier: a.identifier, name: "Alias")
		let b = BLEServiceIdentity(name: "Service B")
		let special = BLEDevice(preview: "Special")
		let other = BLEDevice(preview: "Other")
		let rules: [BLEFacilityRegistration] = [
			.init(a, matching: { $0.id == special.id }) { [Fixture($0), Fixture($0, id: UUID())] },
			.init(alias) { [Fixture($0)] },
			.init(b) { _ in return [] }
		]
		let catalog = FacilityRegistrationIndex(rules, fallback: { [Fixture($0, automatic: false)] })
		XCTAssertEqual(catalog.services, [a, b])
		XCTAssertEqual(catalog.makeFacilities(for: special, service: alias).count, 2)
		XCTAssertEqual(catalog.makeFacilities(for: other, service: a).count, 1)
		XCTAssertTrue(catalog.makeFacilities(for: other, service: b).isEmpty)
		let fallback = catalog.makeFacilities(for: other, service: other.service)
		XCTAssertEqual(fallback.first?.facility.autoConnects, false)
	}

	func testStopIsExplicitAndStaleEntriesCannotStopNewDevices() throws {
		let source = Scanner()
		source.devices = [BLEDevice(preview: "Engine")]
		let repository = FacilityRepository()
		repository.addScanner(source) { [Fixture($0)] }
		let entry = try XCTUnwrap(repository.facilities.first)
		let fixture = try XCTUnwrap(entry.facility as? Fixture)
		XCTAssertEqual(entry.nomenclature.title, "Engine")
		XCTAssertTrue(entry.fullStop())
		XCTAssertTrue(entry.isActive)
		repository.removeScanner(source)
		XCTAssertFalse(entry.fullStop())
		XCTAssertEqual(fixture.stops, 1)
	}

	func testIgnoredDeviceIsEvaluatedOnlyOncePerAppearance() {
		let source = Scanner()
		let device = BLEDevice(preview: "Ignored")
		source.devices = [device]
		let repository = FacilityRepository()
		var attempts = 0
		repository.addScanner(source) { _ in
			attempts += 1
			return []
		}
		repository.refresh()
		XCTAssertEqual(attempts, 1)
		source.devices = []
		repository.refresh()
		source.devices = [device]
		repository.refresh()
		XCTAssertEqual(attempts, 2)
		XCTAssertTrue(repository.facilities.isEmpty)
	}

	func testRepositoryReleaseStopsItsScanners() async throws {
		let source = Scanner()
		source.devices = [BLEDevice(preview: "Signal")]
		var repository: FacilityRepository? = FacilityRepository()
		repository?.addScanner(source) { [Fixture($0)] }
		repository?.setScanning(true)
		let entry = try XCTUnwrap(repository?.facilities.first)
		repository = nil
		try await eventually { entry.isRemoved }
		XCTAssertFalse(source.scanning)
	}

	private func eventually(_ predicate: @MainActor () -> Bool) async throws {
		for _ in 0..<100 {
			if predicate() { return }
			try await Task.sleep(for: .milliseconds(5))
		}
		XCTAssertTrue(predicate())
	}
}
