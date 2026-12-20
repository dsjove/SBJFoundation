import CoreBluetooth
import Dispatch
import Foundation

/// Only unsent writes may be superseded. Submitted writes keep their FIFO slots.
struct BLEWaitingWrites {
	private var pending: [BLEAddress: BLEWrite] = [:]

	mutating func replace(with write: BLEWrite, blocked: Bool) -> BLEWrite? {
		if blocked { return pending.updateValue(write, forKey: write.address) }
		return pending.removeValue(forKey: write.address)
	}

	mutating func discard(_ write: BLEWrite) -> Bool {
		guard pending[write.address]?.id == write.id else { return false }
		pending.removeValue(forKey: write.address)
		return true
	}

	mutating func drain() -> [BLEWrite] {
		defer { pending.removeAll() }
		return Array(pending.values)
	}
}

/// One outstanding CoreBluetooth transition per characteristic.
struct BLENotificationControl {
	private(set) var policy: BLEInitialRead?
	private(set) var pending: Bool?

	mutating func request(_ policy: BLEInitialRead?, active: Bool) -> Bool? {
		self.policy = policy
		guard pending == nil, active != (policy != nil) else { return nil }
		pending = policy != nil
		return pending
	}

	mutating func complete(active: Bool, failure: BLENotificationState.Failure?) -> BLENotificationState {
		let target = pending
		pending = nil
		// A cancellation or new listener may have reversed demand in flight.
		if target != (policy != nil), active != (policy != nil) {
			pending = policy != nil
			return policy == nil ? .disabling : .enabling
		}
		if let failure, target == (policy != nil) { return .failed(failure) }
		guard active == (policy != nil) else { return .failed(.unexpectedState) }
		return active ? .active : .inactive
	}
}

/// One delegate per connection attempt. Never infer the session ID from
/// a later connection to the same peripheral.
final class BLEPeripheralSession: NSObject, CBPeripheralDelegate {
	let id: BLESessionID
	let peripheral: CBPeripheral
	let serviceID: CBUUID
	private let composed: Bool
	var closing = false
	private(set) var lifecycle = BLEConnectionLifecycle.preparing(.initiating)

	func report(_ progress: ConnectionProgress) {
		lifecycle = .preparing(progress)
		sender.yield(.event(.progress(id, progress)))
	}

	private func discoveryFailed(_ error: Error?) {
		let failure = ConnectionError(
			error == nil ? .incompatibleDevice : .discoveryFailed,
			progress: lifecycle.progress,
			underlying: error
		)
		lifecycle = .failed(failure)
		closing = true
		sender.yield(.command(.disconnect(id)))
	}
	private let queue: DispatchSerialQueue
	private let sender: AsyncStream<BLECentralInput>.Continuation
	private var selectedService: CBService?
	private weak var retiredService: CBService?
	private var discoveryPending = false
	private var characteristics: [BLEAddress: CBCharacteristic] = [:]
	private var waiting = BLEWaitingWrites()
	private var confirmations: [BLEAddress: [UUID]] = [:]
	private var notifications: [BLEAddress: BLENotificationControl] = [:]

	init(
		id: BLESessionID,
		service: BLEServiceID,
		peripheral: CBPeripheral,
		queue: DispatchSerialQueue,
		sender: AsyncStream<BLECentralInput>.Continuation
	) {
		self.id = id
		self.peripheral = peripheral
		self.composed = service.composed
		self.serviceID = CBUUID(data: service.bytes)
		self.queue = queue
		self.sender = sender
		super.init()
	}

	private func current(_ peripheral: CBPeripheral) -> Bool {
		dispatchPrecondition(condition: .onQueue(queue))
		return !closing && peripheral === self.peripheral && peripheral.delegate === self
	}

	func peripheralDidUpdateName(_ peripheral: CBPeripheral) {
		reportName(peripheral)
	}

	func reportName(_ peripheral: CBPeripheral) {
		guard current(peripheral), let name = peripheral.name else { return }
		sender.yield(.event(.nameChanged(id, name)))
	}

	private func matches(_ service: CBService) -> Bool {
		BLEUUID.canonical(service.uuid.data) == BLEUUID.canonical(serviceID.data)
	}

	private func address(_ characteristic: CBCharacteristic) -> BLEAddress? {
		let key = BLECharacteristicIdentity(service: serviceID.data, characteristic: characteristic.uuid.data).address
		return characteristics[key] === characteristic ? key : nil
	}

	private func finish(_ token: UUID, _ outcome: BLEWriteOutcome) {
		BLEUARTTrace.record("Write \(token) completed: \(outcome)")
		sender.yield(.event(.writeFinished(id, id: token, outcome: outcome)))
	}

	func read(_ address: BLEAddress) -> Bool {
		guard let characteristic = characteristics[address], characteristic.properties.contains(.read) else {
			return false
		}
		peripheral.readValue(for: characteristic)
		return true
	}

	private func publish(_ address: BLEAddress, state: BLENotificationState) {
		sender.yield(.event(.notificationState(id, address, state)))
	}

	func notify(_ address: BLEAddress, policy: BLEInitialRead?) {
		guard let characteristic = characteristics[address] else {
			publish(address, state: policy == nil ? .inactive : .failed(.characteristicUnavailable))
			return
		}
		let capabilities = BLECharacteristicCapabilities(rawValue: characteristic.properties.rawValue)
		guard capabilities.supportsUpdates else {
			publish(address, state: policy == nil ? .inactive : .failed(.unsupported))
			return
		}
		var control = notifications[address] ?? BLENotificationControl()
		let next = control.request(policy, active: characteristic.isNotifying)
		notifications[address] = control
		if let next {
			peripheral.setNotifyValue(next, for: characteristic)
		} else if control.pending == nil {
			publish(address, state: characteristic.isNotifying ? .active : .inactive)
		}
	}

	/// A write retained for flow control has not reached CoreBluetooth yet.
	func discardWaitingWrite(_ write: BLEWrite) {
		guard waiting.discard(write) else { return }
		finish(write.id, .notSent(.rejected))
	}

	func send(_ write: BLEWrite) {
		guard let characteristic = characteristics[write.address] else {
			finish(write.id, .notSent(.characteristicUnavailable))
			return
		}
		let capabilities = BLECharacteristicCapabilities(rawValue: characteristic.properties.rawValue)
		guard let mode = capabilities.writeMode(preferred: write.mode) else {
			finish(write.id, .notSent(.unsupported))
			return
		}
		let type: CBCharacteristicWriteType = mode == .withResponse ? .withResponse : .withoutResponse
		if let failure = write.sizeFailure(maximum: peripheral.maximumWriteValueLength(for: type)) {
			finish(write.id, .notSent(failure))
			return
		}
		let blocked = mode == .withoutResponse && !peripheral.canSendWriteWithoutResponse
		if let replaced = waiting.replace(with: write, blocked: blocked) {
			finish(replaced.id, .notSent(.replaced))
		}
		guard !blocked else { return }
		if mode == .withResponse {
			confirmations[write.address, default: []].append(write.id)
		}
		BLEUARTTrace.record("TX \(write.id) \(characteristic.uuid) \(mode): \(BLEUARTTrace.hex(write.payload))")
		peripheral.writeValue(write.payload, for: characteristic, type: type)
		sender.yield(.submitted(id, write.id, mode))
		guard mode == .withoutResponse else { return }
		finish(write.id, .sentOnly)
	}

	func discoverService() {
		guard current(peripheral) else { return }
		discoveryPending = true
		report(.discovering)
		peripheral.discoverServices([serviceID])
	}

	func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
		guard current(peripheral), discoveryPending else { return }
		discoveryPending = false
		guard error == nil, let service = peripheral.services?.first(where: { $0 !== retiredService && matches($0) }) else {
			discoveryFailed(error)
			return
		}
		selectedService = service
		retiredService = nil
		report(.configuring)
		peripheral.discoverCharacteristics(nil, for: service)
	}

	func peripheral(
		_ peripheral: CBPeripheral,
		didDiscoverCharacteristicsFor service: CBService,
		error: Error?
	) {
		guard current(peripheral), service === selectedService, lifecycle.progress == .configuring else { return }
		guard error == nil, let discovered = service.characteristics, !discovered.isEmpty else {
			discoveryFailed(error)
			return
		}
		let inventory = BLECharacteristicInventory(entries: discovered.map { characteristic in
			BLECharacteristicInventory.Entry(
				identity: BLECharacteristicIdentity(service: serviceID.data, characteristic: characteristic.uuid.data),
				capabilities: BLECharacteristicCapabilities(rawValue: characteristic.properties.rawValue)
			)
		})
		for (characteristic, entry) in zip(discovered, inventory.entries) {
			let key = entry.identity.address
			characteristics[key] = characteristic
			if !composed || key.bytes.count == 4 {
				peripheral.discoverDescriptors(for: characteristic)
			}
		}
		guard inventory.permitsReadiness(composed: composed) else {
			discoveryFailed(error)
			return
		}
		lifecycle = .ready
		sender.yield(.event(.ready(id, inventory: inventory)))
		for characteristic in discovered {
			if let key = address(characteristic), let value = characteristic.value, !value.isEmpty {
				sender.yield(.event(.value(id, key, value)))
			}
		}
	}

	func peripheral(
		_ peripheral: CBPeripheral,
		didUpdateNotificationStateFor characteristic: CBCharacteristic,
		error: Error?
	) {
		guard current(peripheral), let key = address(characteristic) else { return }
		guard var control = notifications[key] else { return }
		let failure = error.map { error in
			let value = error as NSError
			return BLENotificationState.Failure.transport(domain: value.domain, code: value.code)
		}
		let state = control.complete(active: characteristic.isNotifying, failure: failure)
		notifications[key] = control
		publish(key, state: state)
		if let next = control.pending {
			peripheral.setNotifyValue(next, for: characteristic)
		} else if state == .active, control.policy == .ifEmpty, characteristic.value?.isEmpty ?? true {
			_ = read(key)
		}
	}

	func peripheral(
		_ peripheral: CBPeripheral,
		didUpdateValueFor characteristic: CBCharacteristic,
		error: Error?
	) {
		guard current(peripheral), let key = address(characteristic) else { return }
		if let error {
			let source = error as NSError
			let failure = BLEValueFailure.transport(domain: source.domain, code: source.code)
			sender.yield(.event(.valueFailed(id, key, failure)))
		} else if let value = characteristic.value {
			sender.yield(.event(.value(id, key, value)))
		} else {
			sender.yield(.event(.valueFailed(id, key, .missingValue)))
		}
	}

	func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
		guard current(peripheral) else { return }
		for write in waiting.drain() { send(write) }
	}

	func peripheral(
		_ peripheral: CBPeripheral,
		didWriteValueFor characteristic: CBCharacteristic,
		error: Error?
	) {
		guard current(peripheral), let key = address(characteristic),
			let token = confirmations[key]?.first else { return }
		confirmations[key]?.removeFirst()
		finish(token, error.map { .failure(BLEFailure($0)) } ?? .responseReceived)
	}

	func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidatedServices: [CBService]) {
		guard current(peripheral), let selectedService,
			invalidatedServices.contains(where: { $0 === selectedService }) else { return }
		retiredService = selectedService
		self.selectedService = nil
		let keys = Array(characteristics.keys)
		characteristics.removeAll()
		notifications.removeAll()
		waiting = BLEWaitingWrites()
		confirmations.removeAll()
		if case .ready = lifecycle {
			// The central closes UART and settles direct writes as one transition.
			lifecycle = .preparing(.discovering)
			sender.yield(.event(.invalidated(id, keys)))
		} else {
			// Initial characteristic discovery was interrupted before publication.
			discoverService()
		}
	}
}
