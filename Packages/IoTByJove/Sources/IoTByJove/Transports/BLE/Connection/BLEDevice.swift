//
//  BLEDevice.swift
//  IoTByJove
//
//  Created by David Giovannini on 6/30/21.
//

import Foundation
import Observation
import Collections
import SBJLocalization
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class BLEDevice: NSObject, DeviceIdentifiable, BLECharacteristicAccess {
	private let makeConnection: @MainActor (Bool) -> Void
	@ObservationIgnored private var radio: BLECentralPort?
	@ObservationIgnored private var session: BLESessionID?
	@ObservationIgnored private var detached = false
	@ObservationIgnored private var closing = false

	@SBJExclude
	private(set) var inventory: BLECharacteristicInventory = .empty
	private var valueFailures: [BLEAddress: BLEValueFailure] = [:]
	private var readings: [BLEAddress: Data] = [:]
	private var characteristicDescriptions: [BLECharacteristicIdentity: SBJNomenclature] = [:]
	@ObservationIgnored private var completions: OrderedDictionary<UUID, @MainActor (BLEWriteResult) -> Void> = [:]

	private struct Route {
		let token = UUID()
		let policy: BLEInitialRead
		let receive: @MainActor (Data) -> Void
	}
	@ObservationIgnored private var routes: [BLEAddress: [UUID: Route]] = [:]
	private var notificationStates: [BLEAddress: BLENotificationState] = [:]

	public private(set) var connectionState: ConnectionState = .disconnected()
	@ObservationIgnored private var connectionObservers: [UUID: @MainActor (ConnectionState) -> Void] = [:]

	/// Setup callbacks execute on MainActor only after discovery has installed
	/// the inventory, and again after rediscovery. Callers own cancellation.
	@SBJExclude
	public func observeConnection(_ receive: @escaping @MainActor (ConnectionState) -> Void) -> DeviceSubscription {
		let id = UUID()
		connectionObservers[id] = receive
		receive(connectionState)
		return DeviceSubscription { [weak self] in self?.connectionObservers[id] = nil }
	}

	private func transition(to state: ConnectionState) {
		connectionState = state
		let snapshot = connectionObservers
		for (id, observer) in snapshot where connectionObservers[id] != nil {
			guard connectionState == state else { break }
			observer(state)
		}
	}
	public nonisolated let names: DeviceNames
	public private(set) var peripheralName: String?
	func updateNames(advertised: String?, peripheral: String?) {
		if let value = DeviceNames.usable(peripheral) { peripheralName = value }
		names.updateAdvertised(advertised)
	}

	public let service: BLEServiceIdentity
	public nonisolated let id: UUID

	private static let connectionStateNomenclature = IoTNomenclature.iotConnection
	private static let namesNomenclature = DeviceNames.nomenclature
	private static let peripheralNameNomenclature = #SBJAutoNomenclature(summary: "Latest peripheral name reported by Bluetooth.")
	private static let serviceNomenclature = IoTNomenclature.iotBleService
	private static let connectNomenclature = IoTNomenclature.iotConnect
	private static let disconnectNomenclature = IoTNomenclature.iotDisconnect

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		switch method.sourceName {
		case "connect", "disconnect": .externalCommand
		default: .unspecified
		}
	}

	/// Hardware-independent initializer used by previews and unit tests.
	public init(
		name: String?,
		deviceID: UUID,
		service: BLEServiceIdentity,
		hardwareName: String? = nil,
		makeConnection: @escaping @MainActor (Bool) -> Void
	) {
		id = deviceID
		self.service = service
		names = DeviceNames(hardware: hardwareName, advertised: name, fallback: service.name)
		self.makeConnection = makeConnection
		super.init()
	}

	public convenience init(preview: String) {
		self.init(
			name: preview,
			deviceID: UUID(),
			service: BLEServiceIdentity(name: preview),
			makeConnection: { _ in }
		)
	}

	/// Presentation metadata is independent of discovery, access rights and cached values.
	/// Vendor defaults preserve an application-supplied description unless explicitly replaced.
	public func registerCharacteristicNomenclature(
		_ nomenclature: SBJNomenclature,
		for identity: BLECharacteristicIdentity,
		replaceExisting: Bool = false
	) {
		guard service.contains(identity) else { return }
		if replaceExisting || characteristicDescriptions[identity] == nil {
			characteristicDescriptions[identity] = nomenclature
		}
	}

	public func registerCharacteristicNomenclature(
		_ nomenclature: SBJNomenclature,
		for address: DeviceAddress,
		replaceExisting: Bool = false
	) {
		registerCharacteristicNomenclature(nomenclature, for: service.characteristic(for: address),
			replaceExisting: replaceExisting)
	}

	public func characteristicNomenclature(for identity: BLECharacteristicIdentity) -> SBJNomenclature? {
		characteristicDescriptions[identity]
	}

	/// True if the current inventory contains an unambiguous writable endpoint.
	/// This is a capability observation, not permission or a delivery guarantee.
	@SBJExclude
	public func canWrite(_ address: DeviceAddress?) -> Bool {
		guard !closing, connectionState == .connected, let address else { return false }
		let identity = service.characteristic(for: address)
		return discoveredCharacteristics.contains {
			$0.identity == identity && !$0.ambiguous &&
				($0.capabilities.contains(.write) || $0.capabilities.contains(.writeWithoutResponse))
		}
	}

	public func connect() {
		guard !detached, connectionState.isDisconnected else { return }
		notificationStates.removeAll()
		transition(to: .connecting())
		guard let radio else {
			makeConnection(true)
			return
		}
		let attempt = BLESessionID(peripheral: id)
		session = attempt
		if !radio.submit(.command(.connect(attempt, service: BLEServiceID(service)))) {
			endSession(ConnectionError(.unavailable, progress: .initiating))
		}
	}

	public func disconnect() {
		guard !connectionState.isDisconnected, !closing else { return }
		closing = true
		notificationStates.removeAll()
		guard let radio, let session else {
			makeConnection(false)
			return
		}
		if !radio.submit(.command(.disconnect(session))) { endSession(nil) }
	}

	public func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	) {
		send(data: data, to: service.characteristic(for: value), mode: mode, confirmed: confirmed)
	}

	public func send(
		data: Data,
		to identity: BLECharacteristicIdentity,
		mode: BLEWriteMode = .withoutResponse,
		confirmed: (@MainActor (BLEWriteResult) -> Void)? = nil
	) {
		guard service.contains(identity) else {
			confirmed?(.notSent(.characteristicUnavailable))
			return
		}
		guard let radio, let session, !closing, connectionState == .connected else {
			confirmed?(.notSent(.disconnected))
			return
		}
		let write = BLEWrite(
			address: identity.address,
			payload: data,
			mode: mode
		)
		completions[write.id] = confirmed
		if !radio.submit(.command(.write(session, write))) {
			completions.removeValue(forKey: write.id)?(.notSent(.rejected))
		}
	}

	public func valueFailure(for address: DeviceAddress) -> BLEValueFailure? {
		valueFailure(for: service.characteristic(for: address))
	}

	public func valueFailure(for identity: BLECharacteristicIdentity) -> BLEValueFailure? {
		guard service.contains(identity) else { return nil }
		return valueFailures[identity.address]
	}

	public func cachedValue(for value: DeviceAddress) -> Data? {
		cachedValue(for: service.characteristic(for: value))
	}

	public func cachedValue(for value: BLECharacteristicIdentity) -> Data? {
		guard service.contains(value) else { return nil }
		return readings[value.address]
	}

	@discardableResult
	public func request(value: DeviceAddress) -> BLEReadRequestResult {
		request(value: service.characteristic(for: value))
	}

	@discardableResult
	public func request(value: BLECharacteristicIdentity) -> BLEReadRequestResult {
		guard service.contains(value) else { return .characteristicUnavailable }
		guard let radio, let session, !closing, connectionState == .connected else { return .disconnected }
		guard let entry = inventory.entries.last(where: { $0.identity == value }) else {
			return .characteristicUnavailable
		}
		guard entry.capabilities.contains(.read) else { return .unsupported }
		return radio.submit(.command(.read(session, value.address))) ? .queued : .rejected
	}

	public func notificationState(for address: DeviceAddress) -> BLENotificationState {
		notificationState(for: service.characteristic(for: address))
	}

	public func notificationState(for identity: BLECharacteristicIdentity) -> BLENotificationState {
		guard service.contains(identity) else { return .failed(.characteristicUnavailable) }
		return notificationStates[identity.address] ?? .inactive
	}

	public func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with receive: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		sink(id: id, to: characteristic, initialRead: .ifEmpty, with: receive)
	}

	public func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		initialRead: BLEInitialRead,
		with receive: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		sink(id: id, to: service.characteristic(for: characteristic), initialRead: initialRead, with: receive)
	}

	public func sink(
		id: UUID,
		to characteristic: BLECharacteristicIdentity,
		initialRead: BLEInitialRead = .ifEmpty,
		with receive: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		guard service.contains(characteristic) else { return DeviceSubscription {} }
		let address = characteristic.address
		let previous = policy(for: address)
		let route = Route(policy: initialRead, receive: receive)
		let token = route.token
		routes[address, default: [:]][id] = route
		updateInterest(address, previous: previous)
		return DeviceSubscription { [weak self] in
			guard let self, self.routes[address]?[id]?.token == token else { return }
			let previous = self.policy(for: address)
			self.routes[address]?[id] = nil
			if self.routes[address]?.isEmpty == true { self.routes[address] = nil }
			self.updateInterest(address, previous: previous)
		}
	}

	/// Preview drivers may report connection changes without constructing framework objects.
	public func updatePreviewConnection(_ state: ConnectionState) {
		guard !usesRadio, !connectionState.isDisconnected else { return }
		switch state {
		case .disconnected(let failure):
			endSession(failure)
		case .connecting, .connected:
			guard !closing, case .connecting = connectionState else { return }
			transition(to: state)
		}
	}
}

extension BLEDevice {
	convenience init(
		name: String?,
		deviceID: UUID,
		service: BLEServiceIdentity,
		hardwareName: String? = nil,
		port: BLECentralPort
	) {
		self.init(name: name, deviceID: deviceID, service: service, hardwareName: hardwareName, makeConnection: { _ in })
		radio = port
	}

	func detachRadio() {
		guard radio != nil else { return }
		detached = true
		radio = nil
		if session != nil { endSession(nil) }
	}

	private func policy(for address: BLEAddress) -> BLEInitialRead? {
		guard let observers = routes[address], !observers.isEmpty else { return nil }
		return observers.values.contains { $0.policy == .never } ? .never : .ifEmpty
	}

	private func updateInterest(_ address: BLEAddress, previous: BLEInitialRead?) {
		guard let session, !closing, connectionState == .connected else { return }
		let next = policy(for: address)
		guard previous != next else { return }
		submitInterest(address, session: session)
	}

	private func submitInterest(_ address: BLEAddress, session: BLESessionID) {
		let policy = policy(for: address)
		if policy == nil {
			notificationStates[address] = .disabling
		} else if notificationStates[address] != .active {
			notificationStates[address] = .enabling
		}
		if radio?.submit(.command(.notifications(session, address, policy))) != true {
			notificationStates[address] = .failed(.rejected)
		}
	}

	private func endSession(_ failure: ConnectionError?) {
		let cause = closing ? nil : failure
		session = nil
		closing = false
		inventory = .empty
		valueFailures.removeAll()
		readings.removeAll()
		notificationStates.removeAll()
		let pending = completions
		completions.removeAll()
		transition(to: .disconnected(cause))
		for completion in pending.values { completion(.notSent(.disconnected)) }
	}

	func receive(_ output: BLECentralOutput, for attempt: BLESessionID) {
		guard session == attempt else { return }
		switch output {
		case .publish(.nameChanged(_, let value)) where !closing:
			updateNames(advertised: nil, peripheral: value)
		case .publish(.progress(_, let stage)) where !closing:
			transition(to: .connecting(stage))
		case .publish(.ready(_, let snapshot)) where !closing:
			inventory = snapshot
			for key in routes.keys { submitInterest(key, session: attempt) }
			transition(to: .connected)
		case .publish(.ended(_, let failure)):
			endSession(failure)
		case .rejected(.connect, _):
			endSession(ConnectionError(.connectionFailed, progress: .initiating))
		case .publish(.invalidated(_, _)) where !closing:
			inventory = .empty
			valueFailures.removeAll()
			readings.removeAll()
			notificationStates.removeAll()
			transition(to: .connecting(.discovering))
			// The same FIFO carries all commands submitted against the old inventory.
			if radio?.submit(.command(.rediscover(attempt))) != true {
				endSession(ConnectionError(.unavailable, progress: .discovering))
			}
		case .publish(.value(_, let address, let data)) where !closing:
			valueFailures[address] = nil
			readings[address] = data
			guard !data.isEmpty else { return }
			guard let observers = routes[address] else { return }
			for (id, route) in observers where routes[address]?[id]?.token == route.token {
				route.receive(data)
			}
		case .publish(.valueFailed(_, let address, let failure)) where !closing:
			valueFailures[address] = failure
		case .rejected(.read(_, let address), _) where !closing && connectionState == .connected:
			valueFailures[address] = .rejected
		case .publish(.notificationState(_, let address, let state)) where !closing:
			notificationStates[address] = state
		case .rejected(.notifications(_, let address, _), _) where !closing:
			notificationStates[address] = .failed(.rejected)
		case .rejected(.write(_, let write), _):
			completions.removeValue(forKey: write.id)?(.notSent(.rejected))
		case .publish(.writeFinished(_, _, .interrupted)):
			// A terminal session event follows. Settle after resetting observable
			// state so a reentrant completion can immediately reconnect.
			break
		case .publish(.writeFinished(_, let token, let result)):
			guard let completion = completions.removeValue(forKey: token) else { return }
			switch result {
			case .responseReceived: completion(.responseReceived)
			case .timedOut: completion(.error(BLEWriteError.acknowledgementTimedOut))
			case .sentOnly: completion(.sentOnly)
			case .failure(let failure): completion(.error(NSError(domain: failure.domain, code: failure.code)))
			case .notSent(let reason): completion(.notSent(reason))
			case .interrupted: completion(.notSent(.disconnected))
			}
		default:
			break
		}
	}
}

extension BLEDevice {
	@SBJExclude
	var usesRadio: Bool { radio != nil || detached }

	func uartEndpoint(_ feedback: DeviceAddress) -> (port: BLECentralPort, key: BLEUARTKey)? {
		guard let radio, let session, connectionState == .connected, !closing else { return nil }
		return (radio, BLEUARTKey(session: session, feedback: BLEAddress(feedback)))
	}
}
