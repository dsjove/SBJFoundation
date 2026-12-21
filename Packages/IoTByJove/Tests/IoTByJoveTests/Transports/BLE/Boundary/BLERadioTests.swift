import CoreBluetooth
import Dispatch
import Foundation
import XCTest
import SBJLocalization
@testable import IoTByJove

/// Exercises the production port, routing, and observable client. Only the
/// CoreBluetooth driver is replaced. No Apple framework objects are fabricated.
private final class RadioFixture: BLETransport {
	let queue: DispatchSerialQueue
	let sender: AsyncStream<BLECentralInput>.Continuation
	let peripheral = UUID()
	var previous: BLESessionID?
	var inventory = BLECharacteristicInventory.empty
	var exerciseNames = false
	var initialPeripheralName: String?
	var failFirstConnection = false
	var failNextRead = false
	var failRediscovery = false
	var recovered = false
	var feedback: BLEAddress?
	var onShutdown: (@Sendable () -> Void)?

	init(queue: DispatchSerialQueue, sender: AsyncStream<BLECentralInput>.Continuation) {
		dispatchPrecondition(condition: .onQueue(queue))
		dispatchPrecondition(condition: .notOnQueue(.main))
		self.queue = queue
		self.sender = sender
	}

	func perform(_ command: BLECommand) {
		dispatchPrecondition(condition: .onQueue(queue))
		switch command {
		case .startScan(let scan, let services):
			sender.yield(.event(.radio(.scanning)))
			guard let service = services.first else { return }
			let found = BLEEvent.discovered(scan, peripheral: peripheral, service: service,
				advertisedName: "Sensor", peripheralName: initialPeripheralName)
			sender.yield(.event(found))
			sender.yield(.event(found))
			if exerciseNames {
				sender.yield(.event(.discovered(scan, peripheral: peripheral, service: service,
					advertisedName: "Short", peripheralName: "Full name")))
			}
		case .stopScan:
			sender.yield(.event(.radio(.ready)))
		case .connect(let id, _):
			sender.yield(.event(.progress(id, .establishing)))
			sender.yield(.event(.progress(id, .discovering)))
			if failFirstConnection {
				failFirstConnection = false
				let failure = ConnectionError(.incompatibleDevice, progress: .discovering)
				sender.yield(.event(.ended(id, failure: failure)))
				return
			}
			sender.yield(.event(.progress(id, .configuring)))
			if exerciseNames { sender.yield(.event(.nameChanged(id, "Connected name"))) }
			sender.yield(.event(.ready(id, inventory: inventory)))
		case .rediscover(let id):
			sender.yield(.event(.progress(id, .discovering)))
			if failRediscovery {
				let failure = ConnectionError(.discoveryFailed, progress: .discovering)
				sender.yield(.event(.ended(id, failure: failure)))
				return
			}
			recovered = true
			// The replacement service advertises a different property mask.
			inventory = BLECharacteristicInventory(entries: inventory.entries.map {
				.init(identity: $0.identity, capabilities: $0.capabilities.union(.indicate))
			})
			sender.yield(.event(.progress(id, .configuring)))
			sender.yield(.event(.ready(id, inventory: inventory)))
		case .notifications(let id, let address, let policy):
			guard let policy else {
				if feedback == address { feedback = nil }
				sender.yield(.event(.notificationState(id, address, .inactive)))
				return
			}
			guard let entry = inventory.entries.last(where: { $0.identity.address == address }) else {
				sender.yield(.event(.notificationState(id, address, .failed(.characteristicUnavailable))))
				return
			}
			guard entry.capabilities.supportsUpdates else {
				sender.yield(.event(.notificationState(id, address, .failed(.unsupported))))
				return
			}
			feedback = address
			sender.yield(.event(.notificationState(id, address, .active)))
			guard policy == .ifEmpty else { return }
			if let previous {
				sender.yield(.event(.value(previous, address, Data([99]))))
			}
			sender.yield(.event(.value(id, address, Data([recovered ? 9 : 7]))))
		case .read(let id, let address):
			if failNextRead {
				failNextRead = false
				sender.yield(.event(.valueFailed(id, address, .transport(domain: "fixture", code: 8))))
				return
			}
			sender.yield(.event(.value(id, address, Data([8]))))
		case .write(let id, let write):
			sender.yield(.submitted(id, write.id, write.mode))
			// Simulate a service change while a write is outstanding.
			if write.payload == Data([250]) || write.payload == Data([251]) {
				failRediscovery = write.payload == Data([251])
				feedback = nil
				sender.yield(.event(.invalidated(id, inventory.entries.map { $0.identity.address })))
				sender.yield(.event(.value(id, write.address, Data([99]))))
				sender.yield(.event(.writeFinished(id, id: write.id, outcome: .responseReceived)))
				return
			}
			// Leave zero pending to simulate loss before acknowledgement.
			if write.payload != Data([0]) {
				let outcome: BLEWriteOutcome
				if let entry = inventory.entries.last(where: { $0.identity.address == write.address }) {
					switch entry.capabilities.writeMode(preferred: write.mode) {
					case .withResponse: outcome = .responseReceived
					case .withoutResponse: outcome = .sentOnly
					case nil: outcome = .notSent(.unsupported)
					}
				} else {
					outcome = .notSent(.characteristicUnavailable)
				}
				let result = BLEEvent.writeFinished(id, id: write.id, outcome: outcome)
				sender.yield(.event(result))
				sender.yield(.event(result))
				if write.payload == Data([42]), let feedback {
					sender.yield(.event(.value(id, feedback, Data([43]))))
				}
			}
		case .disconnect(let id):
			previous = id
			sender.yield(.event(.ended(id, failure: nil)))
		}
	}

	func discardWaitingWrite(_ write: BLEWrite, in session: BLESessionID) {
		dispatchPrecondition(condition: .onQueue(queue))
	}

	func shutdown() {
		dispatchPrecondition(condition: .onQueue(queue))
		onShutdown?()
	}
}

@MainActor
final class BLERadioTests: XCTestCase {
	private func eventually(_ condition: @MainActor () -> Bool) async throws {
		let deadline = ContinuousClock.now.advanced(by: .seconds(3))
		while !condition() {
			guard ContinuousClock.now < deadline else { throw Timeout() }
			try Task.checkCancellation()
			await Task.yield()
		}
	}

	private struct Timeout: Error {}

	private func makeClient(failNextRead: Bool = false) -> BLEClient {
		let service = BLEServiceIdentity(name: "Fixture")
		let addresses = [DeviceAddress(
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback
		), DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)]
		let snapshot = BLECharacteristicInventory(entries: addresses.map {
			.init(identity: service.characteristic(for: $0), capabilities: [.read, .write, .writeWithoutResponse, .notify])
		})
		return BLEClient(services: [service], hardwareNames: [:]) {
			let radio = RadioFixture(queue: $0, sender: $1)
			radio.failNextRead = failNextRead
			radio.inventory = snapshot
			return radio
		}
	}

	func testManagerAvailabilityPrecedesScanActivity() {
		XCTAssertEqual(BLERadioState(.poweredOn, scanning: true), .scanning)
		XCTAssertEqual(BLERadioState(.poweredOn, scanning: false), .ready)
		XCTAssertEqual(BLERadioState(.poweredOff, scanning: true), .poweredOff)
		XCTAssertEqual(BLERadioState(.unauthorized, scanning: true), .permissionDenied)
		XCTAssertEqual(BLERadioState(.unsupported, scanning: false), .unsupported)
		XCTAssertEqual(BLERadioState(.resetting, scanning: true), .resetting)
		XCTAssertEqual(BLERadioState(.unknown, scanning: false), .initializing)
	}

	func testValueFailurePreservesCacheUntilFreshValue() async throws {
		let client = makeClient(failNextRead: true)
		client.scanning = true
		try await eventually { !client.devices.isEmpty && client.radioState == .scanning }
		client.scanning = false
		try await eventually { client.radioState == .ready }
		let device = try XCTUnwrap(client.devices.first)
		let key = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		var readings: [Data] = []
		let token = device.sink(id: UUID(), to: key) { readings.append($0) }
		defer { token.cancel() }
		device.connect()
		try await eventually { readings.count == 1 }
		XCTAssertEqual(device.request(value: key), .queued)
		try await eventually { device.valueFailure(for: key) != nil }
		XCTAssertEqual(device.valueFailure(for: key), .transport(domain: "fixture", code: 8))
		XCTAssertEqual(device.cachedValue(for: key), Data([7]))
		XCTAssertEqual(device.notificationState(for: key), .active)
		XCTAssertEqual(device.request(value: key), .queued)
		try await eventually { readings.count == 2 }
		XCTAssertNil(device.valueFailure(for: key))
		XCTAssertEqual(readings, [Data([7]), Data([8])])
	}

	func testSharedInterestAndReplacementTokenLifetime() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		let address = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		let owner = UUID()
		var readings: [Data] = []
		var otherReadings: [Data] = []
		device.connect()
		try await eventually { device.connectionState == .connected }
		let stale = device.sink(id: owner, to: address) { _ in XCTFail() }
		let replacement = device.sink(id: owner, to: address) { readings.append($0) }
		stale.cancel()
		var other: DeviceSubscription? = device.sink(id: UUID(), to: address) { otherReadings.append($0) }
		try await eventually { readings.count == 1 && otherReadings.count == 1 }
		replacement.cancel()
		XCTAssertEqual(device.notificationState(for: address), .active)
		XCTAssertEqual(device.request(value: address), .queued)
		try await eventually { otherReadings.count == 2 }
		XCTAssertEqual(readings, [Data([7])])
		XCTAssertEqual(otherReadings, [Data([7]), Data([8])])
		XCTAssertNotNil(other)
		other = nil
		try await eventually { device.notificationState(for: address) == .inactive }
	}

	func testNotificationReversalsWaitForConfirmation() {
		var control = BLENotificationControl()
		XCTAssertEqual(control.request(.ifEmpty, active: false), true)
		XCTAssertNil(control.request(nil, active: false))
		XCTAssertEqual(control.complete(active: true, failure: nil), .disabling)
		XCTAssertEqual(control.pending, false)
		XCTAssertNil(control.request(.never, active: true))
		XCTAssertEqual(control.complete(active: false, failure: nil), .enabling)
		XCTAssertEqual(control.pending, true)
		XCTAssertEqual(control.complete(active: true, failure: nil), .active)
		XCTAssertEqual(control.policy, .never)
		XCTAssertNil(control.pending)
	}

	func testNotificationFailureKeepsDiagnosticsWithoutRetryLoop() {
		XCTAssertTrue(BLECharacteristicCapabilities.indicate.supportsUpdates)
		XCTAssertTrue(BLECharacteristicCapabilities.notify.supportsUpdates)
		XCTAssertFalse(BLECharacteristicCapabilities.read.supportsUpdates)
		var control = BLENotificationControl()
		let failure = BLENotificationState.Failure.transport(domain: "test", code: 17)
		XCTAssertEqual(control.request(.never, active: false), true)
		XCTAssertEqual(control.complete(active: false, failure: failure), .failed(failure))
		XCTAssertNil(control.pending)
		XCTAssertEqual(control.request(.never, active: false), true)
	}

	func testSubscriptionReadWriteAndReconnect() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		XCTAssertEqual(device.name, "Sensor")
		client.scanning = false
		let key = DeviceAddress(
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback
		)
		var readings: [Data] = []
		let sink = device.sink(id: UUID(), to: key) { value in
			MainActor.preconditionIsolated()
			readings.append(value)
		}
		defer { sink.cancel() }
		device.connect()
		try await eventually { !readings.isEmpty }
		XCTAssertEqual(device.connectionState, .connected)
		XCTAssertEqual(device.cachedValue(for: key), Data([7]))
		XCTAssertEqual(device.request(value: key), .queued)
		try await eventually { readings.count == 2 }
		var results: [String] = []
		device.send(data: Data([2]), to: key) { result in
			if case .sentOnly = result { results.append("sent") }
		}
		device.send(data: Data([1]), to: key, mode: .withResponse) { result in
			MainActor.preconditionIsolated()
			if case .responseReceived = result { results.append("ack") }
		}
		try await eventually { results.count == 2 }
		device.send(data: Data([0]), to: key) { result in
			XCTAssertEqual(device.connectionState, .disconnected(nil))
			if case .notSent(.disconnected) = result { results.append("interrupted") }
		}
		device.disconnect()
		try await eventually { device.connectionState.isDisconnected }
		XCTAssertEqual(results, ["sent", "ack", "interrupted"])
		XCTAssertNil(device.cachedValue(for: key))
		device.connect()
		try await eventually { readings.count >= 3 }
		XCTAssertEqual(readings, [Data([7]), Data([8]), Data([7])])
		XCTAssertEqual(client.devices.count, 1)
	}

	func testRediscoveryClearsCacheAndRestoresOnlyLiveListeners() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		let address = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		var readings: [Data] = []
		var cancelled: [Data] = []
		let keep = device.sink(id: UUID(), to: address) { readings.append($0) }
		let remove = device.sink(id: UUID(), to: address) { cancelled.append($0) }
		defer { keep.cancel() }
		device.connect()
		try await eventually { readings.count == 1 }
		var completions = 0
		device.send(data: Data([250]), to: address, mode: .withResponse) { result in
			completions += 1
			guard case .notSent(.characteristicUnavailable) = result else { return XCTFail() }
			XCTAssertEqual(device.connectionState, .connecting(.discovering))
			XCTAssertNil(device.cachedValue(for: address))
			XCTAssertEqual(device.inventory, .empty)
			XCTAssertEqual(device.notificationState(for: address), .inactive)
			remove.cancel()
		}
		try await eventually { readings.count == 2 }
		XCTAssertEqual(completions, 1)
		XCTAssertEqual(readings, [Data([7]), Data([9])])
		XCTAssertEqual(cancelled, [Data([7])])
		XCTAssertEqual(device.connectionState, .connected)
		XCTAssertEqual(device.notificationState(for: address), .active)
		XCTAssertEqual(device.request(value: address), .queued)
		try await eventually { readings.last == Data([8]) }
	}

	func testRediscoveryFailurePreservesProgress() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		try await eventually { device.connectionState == .connected }
		device.send(data: Data([251]), to: DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx))
		try await eventually { device.connectionState.isDisconnected }
		XCTAssertEqual(device.connectionState, .disconnected(ConnectionError(.discoveryFailed, progress: .discovering)))
		XCTAssertEqual(device.inventory, .empty)
	}

	func testManagedUARTResumesWithFreshWorkOnly() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		let uart = BLEUART(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx), rx, device)
		device.connect()
		uart.connect()
		defer { uart.disconnect() }
		try await eventually { device.notificationState(for: rx) == .active }
		var outcomes: [BLEUARTOutcome] = []
		for byte: UInt8 in [250, 42] {
			uart.submit(Data([byte]), timeout: 2_000) { outcomes.append($0) }
		}
		try await eventually {
			outcomes.count == 2 && device.inventory.entries.first?.capabilities.contains(.indicate) == true
				&& device.notificationState(for: rx) == .active
		}
		XCTAssertEqual(outcomes, [.unavailable, .unavailable])
		XCTAssertNil(device.cachedValue(for: rx))
		let next = await uart.exchange(Data([42]), timeout: 2_000)
		XCTAssertEqual(next, .response(Data([43])))
	}

	func testManagedUARTUsesNotificationAndEndsOnLinkLoss() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		let rx = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		let uart = BLEUART(DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx), rx, device)
		device.connect()
		uart.connect()
		defer { uart.disconnect() }
		try await eventually { device.notificationState(for: rx) == .active }
		XCTAssertNil(device.cachedValue(for: rx))
		let response: Data? = await uart.call(Data([42]), timeout: 2_000) { $0 }
		XCTAssertEqual(response, Data([43]))
		var failures = 0
		for _ in 0..<2 {
			uart.call(Data([0]), timeout: 60_000, response: { data in
				MainActor.preconditionIsolated()
				XCTAssertNil(data)
				failures += 1
			})
		}
		device.disconnect()
		try await eventually { failures == 2 && device.connectionState.isDisconnected }
	}

	func testCancelBeforeReadyAndRetry() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		device.disconnect()
		device.disconnect()
		try await eventually { device.connectionState.isDisconnected }
		XCTAssertEqual(device.connectionState, .disconnected(nil))
		device.connect()
		try await eventually { device.connectionState == .connected }
		XCTAssertEqual(client.devices.count, 1)
	}

	func testRemovalSettlesOutstandingWritesAndDetachesDevice() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		try await eventually { device.connectionState == .connected }
		var calls = 0
		device.send(data: Data([0]), to: DeviceAddress()) { _ in calls += 1 }
		client.removeDevice(device)
		device.connect()
		XCTAssertEqual(device.connectionState, .disconnected(nil))
		XCTAssertEqual(calls, 1)
		XCTAssertTrue(client.devices.isEmpty)
	}

	func testShutdownDiscardsDevicesAndAllowsFreshClient() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		try await eventually { device.connectionState == .connected }
		await client.shutdown()
		XCTAssertFalse(client.scanning)
		XCTAssertTrue(client.devices.isEmpty)
		XCTAssertTrue(device.connectionState.isDisconnected)
		device.connect()
		XCTAssertTrue(device.connectionState.isDisconnected)
		client.scanning = true
		XCTAssertFalse(client.scanning)
		await client.shutdown()
		XCTAssertTrue(client.devices.isEmpty)

		let fresh = makeClient()
		fresh.scanning = true
		try await eventually { !fresh.devices.isEmpty }
		let rediscovered = try XCTUnwrap(fresh.devices.first)
		XCTAssertFalse(rediscovered === device)
		rediscovered.connect()
		try await eventually { rediscovered.connectionState == .connected }
		await fresh.shutdown()
	}

	func testReleasingClientClosesTransport() async throws {
		let shutdown = AsyncStream<Void>.makeStream()
		var client: BLEClient? = BLEClient(services: [BLEServiceIdentity(name: "Fixture")], hardwareNames: [:]) {
			let fixture = RadioFixture(queue: $0, sender: $1)
			fixture.onShutdown = { shutdown.continuation.finish() }
			return fixture
		}
		client?.scanning = true
		try await eventually { client?.devices.isEmpty == false }
		weak let released = client
		client = nil
		XCTAssertNil(released)
		try await withThrowingTaskGroup(of: Void.self) { group in
			group.addTask { for await _ in shutdown.stream {} }
			group.addTask {
				try await Task.sleep(for: .seconds(3))
				throw Timeout()
			}
			defer { group.cancelAll() }
			_ = try await group.next()
		}
	}
}

extension BLERadioTests {
	func testManagedDiscoveryFailureAllowsRetryWithoutRemovingDevice() async throws {
		let client = BLEClient(services: [BLEServiceIdentity(name: "Fixture")], hardwareNames: [:]) {
			let radio = RadioFixture(queue: $0, sender: $1)
			radio.failFirstConnection = true
			return radio
		}
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		try await eventually { device.connectionState.isDisconnected }
		let failure = ConnectionError(.incompatibleDevice, progress: .discovering)
		XCTAssertEqual(device.connectionState, .disconnected(failure))
		device.connect()
		try await eventually { device.connectionState == .connected }
		XCTAssertTrue(client.devices.first === device)
	}
}

extension BLERadioTests {
	func testNameUpdatesPreserveIdentityAndExplicitNameAcrossScans() async throws {
		let client = BLEClient(services: [BLEServiceIdentity(name: "Fixture")], hardwareNames: [:]) {
			let radio = RadioFixture(queue: $0, sender: $1)
			radio.exerciseNames = true
			return radio
		}
		client.scanning = true
		try await eventually { client.devices.first?.peripheralName == "Full name" }
		let device = try XCTUnwrap(client.devices.first)
		XCTAssertEqual(device.advertisedName, "Short")
		XCTAssertEqual(device.peripheralName, "Full name")
		// The first discovery had no hardware name. A later observation is diagnostic only.
		XCTAssertNil(device.names.hardware)
		client.scanning = false
		device.connect()
		try await eventually { device.connectionState == .connected }
		XCTAssertEqual(device.peripheralName, "Connected name")
		XCTAssertNil(device.names.hardware)
		XCTAssertEqual(device.name, "Short")
		device.name = "Panel"
		device.disconnect()
		try await eventually { device.connectionState.isDisconnected }
		client.scanning = true
		try await eventually { device.peripheralName == "Full name" }
		XCTAssertEqual(client.devices.count, 1)
		XCTAssertTrue(client.devices.first === device)
		XCTAssertEqual(device.name, "Panel")
		XCTAssertEqual(device.reportedName, "Panel")
		XCTAssertNil(device.names.hardware)
		device.name = ""
		XCTAssertEqual(device.name, "Short")
	}

	func testHardwareNameUsesFirstDiscoveryOrConfiguredFallback() async throws {
		let service = BLEServiceIdentity(name: "Fixture")
		let cases: [(initial: String?, expected: String)] = [
			("Initial hardware", "Initial hardware"),
			(nil, "Configured hardware")
		]
		for (initial, expected) in cases {
			let client = BLEClient(services: [service], hardwareNames: [service: "Configured hardware"]) {
				let radio = RadioFixture(queue: $0, sender: $1)
				radio.initialPeripheralName = initial
				radio.exerciseNames = true
				return radio
			}
			client.scanning = true
			try await eventually { client.devices.first?.peripheralName == "Full name" }
			let device = try XCTUnwrap(client.devices.first)
			XCTAssertEqual(device.names.hardware, expected)
			XCTAssertEqual(device.names.advertised, "Short")
			client.scanning = false
			device.connect()
			try await eventually { device.connectionState == .connected }
			XCTAssertEqual(device.peripheralName, "Connected name")
			XCTAssertEqual(device.names.hardware, expected)
			device.disconnect()
			try await eventually { device.connectionState.isDisconnected }
		}
	}

	func testMissingAndBlankReportsPreserveUsefulNames() {
		let service = BLEServiceIdentity(name: "Fallback")
		let device = BLEDevice(name: " ", deviceID: UUID(), service: service) { _ in }
		XCTAssertEqual(device.name, "Fallback")
		device.updateNames(advertised: "Alpha", peripheral: nil)
		XCTAssertEqual(device.name, "Alpha")
		device.updateNames(advertised: nil, peripheral: "Beta")
		device.updateNames(advertised: " ", peripheral: "\n")
		XCTAssertEqual(device.advertisedName, "Alpha")
		XCTAssertEqual(device.name, "Alpha")
		device.updateNames(advertised: "New", peripheral: nil)
		XCTAssertEqual(device.advertisedName, "New")
		XCTAssertEqual(device.name, "New")
	}
}

extension BLERadioTests {
	func testPreviewUpdatesCannotOverrideRadioOrReviveDetachedDevice() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertEqual(device.connectionState, .connecting(.initiating))
		try await eventually { device.connectionState == .connected }
		device.updatePreviewConnection(.disconnected(nil))
		XCTAssertEqual(device.connectionState, .connected)
		client.removeDevice(device)
		device.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertEqual(device.connectionState, .disconnected(nil))
	}

	func testFeedbackDoesNotCrossCharacteristicAddresses() async throws {
		let client = makeClient()
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		let first = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.tx)
		let second = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: UARTChannel.rx)
		var a: [Data] = []
		var b: [Data] = []
		let owner = UUID()
		let tx = device.sink(id: owner, to: first) { a.append($0) }
		let rx = device.sink(id: owner, to: second) { b.append($0) }
		defer { tx.cancel(); rx.cancel() }
		device.connect()
		try await eventually { a.count == 1 && b.count == 1 }
		tx.cancel()
		try await eventually { device.notificationState(for: first) == .inactive }
		XCTAssertEqual(device.notificationState(for: second), .active)
		device.request(value: second)
		try await eventually { b.count == 2 }
		XCTAssertEqual(a, [Data([7])])
		XCTAssertEqual(b, [Data([7]), Data([8])])
		XCTAssertEqual(device.cachedValue(for: first), Data([7]))
		XCTAssertEqual(device.cachedValue(for: second), Data([8]))
		device.disconnect()
		try await eventually { device.connectionState.isDisconnected }
		XCTAssertNil(device.cachedValue(for: first))
		XCTAssertNil(device.cachedValue(for: second))
	}
}

extension BLERadioTests {
	func testExplicitIdentityRoutesThroughSelectedServiceOnly() async throws {
		let service = BLEServiceIdentity(standard: .battery)
		let other = BLEServiceIdentity(standard: .deviceInformation)
		let level = service.characteristic(.batteryLevel)
		let wrong = other.characteristic(.batteryLevel)
		let foreign = try XCTUnwrap(service.characteristic(identifier: "00002A19-1111-2222-3333-444455556666"))
		let writeOnly = try XCTUnwrap(service.characteristic(identifier: "2A21"))
		let inventory = BLECharacteristicInventory(entries: [
			.init(identity: writeOnly, capabilities: [.write]),
			.init(identity: level, capabilities: [.read, .notify]),
			.init(identity: foreign, capabilities: [.read, .write])
		])
		let client = BLEClient(services: [service], hardwareNames: [:]) {
			let radio = RadioFixture(queue: $0, sender: $1)
			radio.inventory = inventory
			return radio
		}
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		XCTAssertEqual(device.inventory, .empty)
		var readings: [Data] = []
		let sink = device.sink(id: UUID(), to: level) { readings.append($0) }
		defer { sink.cancel() }
		device.connect()
		try await eventually { !readings.isEmpty }
		XCTAssertEqual(device.inventory, inventory)
		let rows = device.discoveredCharacteristics
		XCTAssertEqual(rows.map(\.identity), [writeOnly, level, foreign])
		XCTAssertEqual(rows.map(\.canRead), [false, true, true])
		XCTAssertEqual(rows.first { $0.identity == level }?.decoded, "7%")
		let original = try XCTUnwrap(rows.first { $0.identity == foreign })
		XCTAssertEqual(original.label, original.uuid)
		let custom = SBJNomenclature(title: "Custom sensor", summary: "Fixture reading")
		device.registerCharacteristicNomenclature(custom, for: foreign)
		device.registerCharacteristicNomenclature(.init(title: "Other service"), for: wrong)
		device.registerCharacteristicNomenclature(.init(title: "Vendor default"), for: foreign)
		XCTAssertNil(device.characteristicNomenclature(for: wrong))
		let named = try XCTUnwrap(device.discoveredCharacteristics.first { $0.identity == foreign })
		XCTAssertEqual(named.nomenclature, custom)
		XCTAssertEqual(named.label, custom.title)
		XCTAssertEqual(named.uuid, original.uuid)
		XCTAssertEqual(named.capabilities, original.capabilities)
		XCTAssertEqual(named.cached, original.cached)
		let replacement = SBJNomenclature(title: "Application override")
		device.registerCharacteristicNomenclature(replacement, for: foreign, replaceExisting: true)
		XCTAssertEqual(device.discoveredCharacteristics.first { $0.identity == foreign }?.label, replacement.title)
		XCTAssertEqual(device.discoveredCharacteristics.first { $0.identity == level }?.label,
			rows.first { $0.identity == level }?.label)
		XCTAssertNil(device.cachedValue(for: wrong))
		var refused = false
		device.send(data: Data([1]), to: wrong) { if case .notSent(.characteristicUnavailable) = $0 { refused = true } }
		XCTAssertTrue(refused)
		XCTAssertEqual(device.request(value: wrong), .characteristicUnavailable)
		XCTAssertEqual(device.request(value: try XCTUnwrap(service.characteristic(identifier: "2A20"))), .characteristicUnavailable)
		XCTAssertEqual(device.request(value: writeOnly), .unsupported)
		let unsupported = device.sink(id: UUID(), to: writeOnly) { _ in XCTFail() }
		defer { unsupported.cancel() }
		try await eventually { device.notificationState(for: writeOnly) == .failed(.unsupported) }
		XCTAssertEqual(device.request(value: foreign), .queued)
		try await eventually { device.cachedValue(for: foreign) == Data([8]) }
		XCTAssertEqual(readings, [Data([7])])
		XCTAssertEqual(device.cachedValue(for: level), Data([7]))
		var written = false
		device.send(data: Data([1]), to: foreign) { if case .responseReceived = $0 { written = true } }
		try await eventually { written }
		device.disconnect()
		try await eventually { device.connectionState.isDisconnected }
		XCTAssertEqual(device.inventory, .empty)
		XCTAssertNil(device.cachedValue(for: foreign))
		XCTAssertTrue(device.discoveredCharacteristics.isEmpty)
		XCTAssertEqual(rows.first { $0.identity == level }?.decoded, "7%")
	}

	func testRepeatedIdentifiersRemainVisibleAndUnbound() async throws {
		let service = BLEServiceIdentity(standard: .deviceInformation)
		let model = service.characteristic(.modelNumber)
		let client = BLEClient(services: [service], hardwareNames: [:]) {
			let radio = RadioFixture(queue: $0, sender: $1)
			radio.inventory = .init(entries: [
				.init(identity: model, capabilities: [.read]),
				.init(identity: model, capabilities: [.read, .notify])
			])
			return radio
		}
		client.scanning = true
		try await eventually { !client.devices.isEmpty }
		let device = try XCTUnwrap(client.devices.first)
		device.connect()
		try await eventually { device.connectionState == .connected }
		let readings = device.discoveredCharacteristics
		XCTAssertEqual(readings.map(\.id), [0, 1])
		XCTAssertTrue(readings.allSatisfy { $0.ambiguous && !$0.canRead && $0.cached == nil })
		device.disconnect()
	}
}
