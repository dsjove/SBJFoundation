import Foundation
import Observation
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJLocalization
#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
import IoTAI
#endif

/// Application state and operations, independent of any assistant implementation.
@MainActor
@Observable
final class ExplorerController {
	private(set) var catalog: SampleCatalog
	private var sessions: [FacilityEntry.ID: DeviceSelection] = [:]
	private(set) var route: FacilityEntry.ID?
	var session: DeviceSelection? { route.flatMap { sessions[$0] } }
	var selected: FacilityEntry? { session?.entry }
	var closing: Bool { session?.closing ?? false }

	/// Watch navigation is the owner of the connection; other platforms retain
	/// independently operating devices until explicit disconnect or app exit.
	var navigationOwnsConnection: Bool {
		#if os(watchOS)
		true
		#else
		false
		#endif
	}

	var selectionBlocked: Bool { resettingScanner || (navigationOwnsConnection && !sessions.isEmpty) }
	private(set) var resettingScanner = false
	private(set) var status = ""
	private var visible = false
	private var foreground = false
	private var scanRequested = true
	@ObservationIgnored private var statusReceiver: (@MainActor (String) -> Void)?
	@ObservationIgnored private var pendingStatuses: [String] = []

	init(catalog: SampleCatalog) {
		self.catalog = catalog
	}

	var isActive: Bool { visible && foreground }

	/// Attach an optional presentation consumer without requiring one for app operations.
	/// Drain buffered events once, in order, then deliver every status synchronously.
	func attachStatusReceiver(_ receive: (@MainActor (String) -> Void)?) {
		statusReceiver = receive
		guard let receive else { return }
		let pending = pendingStatuses
		pendingStatuses.removeAll()
		for event in pending { receive(event) }
	}

	private func postStatus(_ text: String) {
		status = text
		if let statusReceiver {
			statusReceiver(text)
		} else {
			// Bound the backlog on platforms where there will never be an AI consumer.
			pendingStatuses.append(text)
			if pendingStatuses.count > 100 { pendingStatuses.removeFirst() }
		}
	}

	func appear(active: Bool) {
		visible = true
		foreground = active
		synchronizeScan()
	}

	func phaseChanged(active: Bool, background: Bool) {
		foreground = active
		if background {
			close()
		} else if isActive {
			synchronizeScan()
		}
	}

	/// Preserve manual scan intent separately from platform and lifecycle restrictions.
	func setScanning(_ enabled: Bool) {
		guard !resettingScanner else { return }
		scanRequested = enabled
		synchronizeScan()
	}

	private func synchronizeScan() {
		catalog.repository.setScanning(isActive && !resettingScanner && scanRequested && (!navigationOwnsConnection || (route == nil && sessions.isEmpty)))
	}

	func disappear() {
		visible = false
		close()
	}

	func select(_ id: FacilityEntry.ID?) {
		guard id != route else { return }
		guard let id else {
			let previous = session
			route = nil
			if navigationOwnsConnection, let previous { disconnect(previous) }
			synchronizeScan()
			return
		}
		guard isActive, !resettingScanner else { return }
		if let retained = sessions[id] {
			guard !navigationOwnsConnection else { return }
			route = id
			if !retained.closing { postConnectionStatus(retained) }
			return
		}
		guard !selectionBlocked,
			let entry = catalog.repository.facilities.first(where: { $0.id == id }),
			let facility = entry.value as? any BLEFacility,
			facility.device.connectionState.isDisconnected else { return }

		// On Watch, stop discovery before requesting the physical connection.
		route = id
		synchronizeScan()
		entry.connect()
		let active = DeviceSelection(entry: entry, facility: facility)
		sessions[id] = active
		if entry.value is CubeFacility, active.cube == nil {
			release(active, "Unable to open device.")
		}
		observeConnection(active)
	}

	/// The host observes all retained sessions, even when their controls or the
	/// root view are not visible. Rearm before delivering the current state.
	private func observeConnection(_ active: DeviceSelection) {
		guard sessions[active.entry.id] === active else { return }
		let state = withObservationTracking {
			active.entry.connectionState
		} onChange: { [weak self, weak active] in
			Task { @MainActor in
				guard let self, let active else { return }
				self.observeConnection(active)
			}
		}
		connectionChanged(active, state: state)
	}

	private func connectionChanged(_ active: DeviceSelection, state: ConnectionState) {
		guard sessions[active.entry.id] === active else { return }
		if case .disconnected(let failure) = state {
			if case .releasing(let message) = active.phase {
				finish(active, message)
			} else if case .stopping = active.phase {
				release(active, "Connection ended before stop confirmation. Check the device’s outputs.")
			} else {
				let text = failure?.reason == .connectionLost
					? "\(state.presentedValue). Check the device’s outputs."
					: state.presentedValue
				release(active, text)
			}
		} else if !active.closing {
			postConnectionStatus(active)
		}
	}

	private func postConnectionStatus(_ active: DeviceSelection) {
		let text = "\(active.entry.name): \(active.entry.connectionState.presentedValue)"
		if status != text { postStatus(text) }
	}

	private func close() {
		catalog.saveTags()
		catalog.repository.setScanning(false)
		route = nil
		for active in Array(sessions.values) { disconnect(active) }
	}

	/// Rebuild the entire discovery graph without replacing application layout,
	/// assistant state or saved device labels. Stop equipment before teardown.
	func resetScanner() {
		guard isActive, !resettingScanner else { return }
		resettingScanner = true
		let hadConnections = !sessions.isEmpty
		let previous = catalog
		close()
		postStatus("Resetting scanner…")
		Task {
			// Normal stop/disconnect proceeds through the session observers.
			// A lost radio must not leave Reset waiting forever.
			let deadline = ContinuousClock.now.advanced(by: .seconds(15))
			while !sessions.isEmpty, ContinuousClock.now < deadline {
				do { try await Task.sleep(for: .milliseconds(100)) }
				catch { break }
			}
			let incomplete = !sessions.isEmpty
			sessions.removeAll()
			previous.saveTags()
			previous.repository.shutdown()
			await previous.client.shutdown()
			catalog = SampleCatalog()
			scanRequested = true
			resettingScanner = false
			synchronizeScan()
			if incomplete {
				postStatus("Scanner reset after incomplete shutdown. Check device outputs.")
			} else if hadConnections {
				postStatus("Scanner reset. Check previously connected device outputs.")
			} else {
				postStatus("Scanner reset.")
			}
		}
	}

	func report() -> SystemReport? {
		guard isActive, !resettingScanner, !sessions.values.contains(where: { $0.closing }) else { return nil }
		return catalog.system.report(selected: selected?.id)
	}

	func requestSystemStop(matching expected: SystemReport) -> Bool {
		guard isActive, !resettingScanner, !sessions.values.contains(where: { $0.closing }) else { return false }
		let attempted = catalog.system.requestAllOff(matching: expected, selected: selected?.id)
		if attempted { postStatus("Stop requested. Verify the outputs.") }
		return attempted
	}

	#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
	/// Only the application knows which discovered entries it can safely operate.
	func assistantSnapshot() -> IoTAISnapshot? {
		guard let report = report() else { return nil }
		let facilities = catalog.repository.facilities.map { entry in
			let canConnect = !selectionBlocked && sessions[entry.id] == nil
				&& (entry.value as? any BLEFacility)?.device.connectionState.isDisconnected == true
			let canDisconnect = sessions[entry.id].map { !$0.closing } ?? false
			return FacilityManagementTarget(entry: entry, canConnect: canConnect, canDisconnect: canDisconnect)
		}
		return IoTAISnapshot(
			report: report,
			facilities: facilities,
			canStartDiscovery: !scanRequested,
			canPauseDiscovery: scanRequested
		)
	}

	func performAssistantAction(_ action: IoTAIFacilityAction, matching expected: IoTAISnapshot) -> Bool {
		guard assistantSnapshot() == expected else { return false }
		switch action {
		case .allOff:
			return requestSystemStop(matching: expected.report)
		case .setScanning(let enabled):
			guard enabled ? expected.canStartDiscovery : expected.canPauseDiscovery else { return false }
			setScanning(enabled)
			return true
		case .connect(let id):
			guard expected.facilities.contains(where: { $0.id == id && $0.status.canConnect }) else { return false }
			select(id)
			return sessions[id] != nil
		case .disconnect(let id):
			guard expected.facilities.contains(where: { $0.id == id && $0.status.canDisconnect }),
				let active = sessions[id], !active.closing else { return false }
			disconnect(active)
			return true
		}
	}
	#endif

	func request(
		_ value: Double,
		output: PowerChannel<BLEUARTOutcome>,
		active: DeviceSelection
	) {
		guard isActive, session === active, active.available else { return }
		if output.request(value) { status = "" }
	}

	func zeroOutputs(_ active: DeviceSelection) {
		guard session === active, active.available else { return }
		active.cube?.fullStop()
		postStatus("All off requested. Check the device.")
	}

	func disconnect(_ active: DeviceSelection) {
		guard sessions[active.entry.id] === active, !active.closing else { return }
		guard let cube = active.cube else {
			release(active, "Disconnected.")
			return
		}
		guard let stop = cube.beginShutdown() else {
			release(active, active.device.connectionState.isDisconnected
				? "Disconnected. Check the device’s outputs." : "Connection cancelled.")
			return
		}
		active.phase = .stopping
		postStatus("\(active.entry.name): Stopping…")
		Task {
			let acknowledged = await stop.value
			guard sessions[active.entry.id] === active, case .stopping = active.phase else { return }
			let text = acknowledged ? "Stop acknowledged. Check the device." : "Stop unconfirmed. Check the device."
			release(active, text)
		}
	}

	/// The stop exchange must finish before releasing the facility. Retain the
	/// connection record until the transport reports that it has disconnected.
	private func release(_ active: DeviceSelection, _ text: String) {
		guard sessions[active.entry.id] === active else { return }
		if case .releasing = active.phase { return }
		active.phase = .releasing(text)
		active.entry.disconnect()
		if active.entry.connectionState.isDisconnected {
			finish(active, text)
		} else {
			postStatus("\(active.entry.name): Disconnecting…")
		}
	}

	private func finish(_ active: DeviceSelection, _ text: String) {
		guard sessions[active.entry.id] === active else { return }
		if route == active.entry.id { route = nil }
		sessions.removeValue(forKey: active.entry.id)
		postStatus("\(active.entry.name): \(text)")
		synchronizeScan()
	}
}
