import Foundation
import Observation
import IoTByJove
import SBJLocalization

/// The application supplies an installation and persistence; the host owns UI-driven BLE sessions.
@MainActor
public protocol BLEFacilityConfiguration: AnyObject {
	var repository: FacilityRepository { get }
	var client: BLEClient { get }
	var system: FacilitySystem { get }
	func save()
}

/// Optional reusable lifecycle coordinator for a BLE-based application.
@MainActor
@Observable
public final class BLEFacilityHost<Configuration: BLEFacilityConfiguration> {
	public private(set) var configuration: Configuration
	private var sessions: [FacilityEntry.ID: FacilityHostSession] = [:]
	public private(set) var route: FacilityEntry.ID?
	public var session: FacilityHostSession? { route.flatMap { sessions[$0] } }
	public var selected: FacilityEntry? { session?.entry }
	public var closing: Bool { session?.closing ?? false }

	/// When true, leaving the navigation destination releases its connection.
	private let navigationOwnsConnection: Bool
	private let rebuild: @MainActor () -> Configuration
	public let log: FacilityEventLog

	public var discoveryRequested: Bool { scanRequested }
	public var selectionBlocked: Bool { resettingScanner || (navigationOwnsConnection && !sessions.isEmpty) }
	public private(set) var resettingScanner = false
	private var status = ""
	private var visible = false
	private var foreground = false
	private var scanRequested = true
	@ObservationIgnored private var statusReceiver: (@MainActor (String) -> Void)?
	@ObservationIgnored private var pendingStatuses: [String] = []

	public init(
		configuration: Configuration,
		navigationOwnsConnection: Bool,
		rebuild: @escaping @MainActor () -> Configuration,
		log: FacilityEventLog = FacilityEventLog(capacity: 200)
	) {
		self.configuration = configuration
		self.navigationOwnsConnection = navigationOwnsConnection
		self.rebuild = rebuild
		self.log = log
	}

	public var isActive: Bool { visible && foreground }

	/// Attach an optional presentation consumer without requiring one for app operations.
	/// Drain buffered events once, in order, then deliver every status synchronously.
	public func attachStatusReceiver(_ receive: (@MainActor (String) -> Void)?) {
		statusReceiver = receive
		guard let receive else { return }
		let pending = pendingStatuses
		pendingStatuses.removeAll()
		for event in pending { receive(event) }
	}

	private func postStatus(_ text: String) {
		status = text
		log.append(text)
		if let statusReceiver {
			statusReceiver(text)
		} else {
			// Bound the backlog on platforms where there will never be an AI consumer.
			pendingStatuses.append(text)
			if pendingStatuses.count > 100 { pendingStatuses.removeFirst() }
		}
	}

	public func appear(active: Bool) {
		visible = true
		foreground = active
		synchronizeScan()
	}

	public func phaseChanged(active: Bool, background: Bool) {
		foreground = active
		if background {
			close()
		} else if isActive {
			synchronizeScan()
		}
	}

	/// Preserve manual scan intent separately from platform and lifecycle restrictions.
	public func setScanning(_ enabled: Bool) {
		guard !resettingScanner else { return }
		let changed = scanRequested != enabled
		scanRequested = enabled
		synchronizeScan()
		if changed { postStatus(enabled ? "Discovery requested." : "Discovery paused.") }
	}

	private func synchronizeScan() {
		configuration.repository.setScanning(isActive && !resettingScanner && scanRequested && (!navigationOwnsConnection || (route == nil && sessions.isEmpty)))
	}

	public func disappear() {
		visible = false
		close()
	}

	public func select(_ id: FacilityEntry.ID?) {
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
			guard !navigationOwnsConnection, !retained.entry.isRemoved else { return }
			route = id
			if !retained.closing { postConnectionStatus(retained) }
			return
		}
		guard let entry = configuration.repository.facilities.first(where: { $0.id == id }),
			canConnect(entry) else { return }

		// On Watch, stop discovery before requesting the physical connection.
		route = id
		synchronizeScan()
		entry.connect()
		let active = FacilityHostSession(entry: entry)
		sessions[id] = active
		observeConnection(active)
	}


	/// The same connection admission is used by navigation and assistant review.
	public func canConnect(_ entry: FacilityEntry) -> Bool {
		guard isActive, !selectionBlocked, !entry.isRemoved, sessions[entry.id] == nil else { return false }
		let siblings = sessions.values.filter { $0.entry.facility.connection === entry.facility.connection }
		if siblings.isEmpty { return entry.connectionState.isDisconnected }
		return !navigationOwnsConnection && !entry.connectionState.isDisconnected
			&& siblings.allSatisfy { !$0.closing && $0.entry.isActive }
	}

    /// Bind existing facility properties to the same lifecycle used by navigation.
    public func bindConnectionControls() {
        for entry in configuration.repository.facilities {
            guard let facility = entry.facility as? any FacilityConnectionControlling else { continue }
            facility.connectionAdmission = { [weak self, weak entry] requested in
                guard let self, let entry else { return false }
                return self.canRequestConnection(requested, for: entry)
            }
            facility.connectionRequest = { [weak self, weak entry] requested in
                guard let self, let entry, self.canRequestConnection(requested, for: entry) else { return }
                if requested {
                    if self.activeSession(for: entry) == nil { self.select(entry.id) }
                } else if let active = self.activeSession(for: entry) {
                    self.disconnect(active)
                }
            }
        }
    }

    private func canRequestConnection(_ requested: Bool, for entry: FacilityEntry) -> Bool {
        guard isActive, !resettingScanner, !entry.isRemoved,
              configuration.repository.facilities.contains(where: { $0 === entry }) else { return false }
        if let active = activeSession(for: entry) { return !active.closing }
        return requested ? canConnect(entry) : entry.connectionState.isDisconnected
    }

	public func activeSession(for entry: FacilityEntry) -> FacilityHostSession? {
		guard let active = sessions[entry.id], active.entry === entry, !entry.isRemoved else { return nil }
		return active
	}


	/// The host observes all retained sessions, even when their controls or the
	/// root view are not visible. Rearm before delivering the current state.
	private func observeConnection(_ active: FacilityHostSession) {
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

	private func connectionChanged(_ active: FacilityHostSession, state: ConnectionState) {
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

	private func postConnectionStatus(_ active: FacilityHostSession) {
		let text = "\(active.entry.name): \(active.entry.connectionState.presentedValue)"
		if status != text { postStatus(text) }
	}

	private func close() {
		configuration.save()
		configuration.repository.setScanning(false)
		route = nil
		for active in Array(sessions.values) { disconnect(active) }
	}

	/// Rebuild the entire discovery graph without replacing application layout,
	/// assistant state or saved device labels. Stop equipment before teardown.
	public func resetScanner() {
		guard isActive, !resettingScanner else { return }
		resettingScanner = true
		let hadConnections = !sessions.isEmpty
		let previous = configuration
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
			previous.save()
			previous.repository.shutdown()
			await previous.client.shutdown()
			configuration = rebuild()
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

	public func report() -> SystemReport? {
		guard isActive, !resettingScanner, !sessions.values.contains(where: { $0.closing }) else { return nil }
		return configuration.system.report(selected: selected?.id)
	}

	public func requestSystemStop(matching expected: SystemReport) -> Bool {
		guard isActive, !resettingScanner, !sessions.values.contains(where: { $0.closing }) else { return false }
		let attempted = configuration.system.requestAllOff(matching: expected, selected: selected?.id)
		if attempted { postStatus("Stop requested. Verify the outputs.") }
		return attempted
	}

	public func viewContext(for active: FacilityHostSession) -> FacilityViewContext {
		.init(
			entry: active.entry,
			repository: configuration.repository,
			disconnect: { self.disconnect(active) },
			canRequest: { self.isActive && !self.resettingScanner && self.session === active && active.available }
		)
	}

	public func disconnect(_ active: FacilityHostSession) {
		guard sessions[active.entry.id] === active, !active.closing else { return }
		guard let stop = active.entry.facility.prepareDisconnect() else {
			release(active, "Disconnected.")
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
	/// connection record until the transport reports that it has disconnected,
	/// unless another logical session still owns the shared physical link.
	private func release(_ active: FacilityHostSession, _ text: String) {
		guard sessions[active.entry.id] === active else { return }
		if case .releasing = active.phase { return }
		active.phase = .releasing(text)
		active.entry.disconnect()
		if active.entry.connectionState.isDisconnected || sessions.values.contains(where: {
			$0 !== active && $0.entry.isActive && $0.entry.facility.connection === active.entry.facility.connection
		}) {
			finish(active, text)
		} else {
			postStatus("\(active.entry.name): Disconnecting…")
		}
	}

	private func finish(_ active: FacilityHostSession, _ text: String) {
		guard sessions[active.entry.id] === active else { return }
		if route == active.entry.id { route = nil }
		sessions.removeValue(forKey: active.entry.id)
		postStatus("\(active.entry.name): \(text)")
		synchronizeScan()
	}
}
