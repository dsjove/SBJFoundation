import CoreBluetooth
import Dispatch
import Foundation

extension BLEFailure {
	init(_ error: Error) {
		let source = error as NSError
		self.init(domain: source.domain, code: source.code)
	}
}

/// This delegate never leaves the executor that creates it. CoreBluetooth
/// dispatches both manager and peripheral callbacks to that same queue.
final class BLERadio: NSObject, BLETransport, CBCentralManagerDelegate {
	private let queue: DispatchSerialQueue
	private let sender: AsyncStream<BLECentralInput>.Continuation
	private let manager: CBCentralManager
	private var scan: (id: BLEScanID, services: [BLEServiceID])?
	private var discovered: [UUID: (peripheral: CBPeripheral, service: BLEServiceID)] = [:]
	private var sessions: [UUID: BLEPeripheralSession] = [:]

	init(queue: DispatchSerialQueue, sender: AsyncStream<BLECentralInput>.Continuation) {
		dispatchPrecondition(condition: .onQueue(queue))
		self.queue = queue
		self.sender = sender
		manager = CBCentralManager(delegate: nil, queue: queue)
		super.init()
		manager.delegate = self
	}

	func perform(_ command: BLECommand) {
		dispatchPrecondition(condition: .onQueue(queue))
		switch command {
		case .startScan(let id, let services):
			discovered.removeAll()
			scan = (id, services)
			resumeScan()
		case .stopScan(let id):
			guard scan?.id == id else { return }
			scan = nil
			if manager.isScanning { manager.stopScan() }
			reportRadio()
		case .connect(let id, let service):
			guard manager.state == .poweredOn,
				let peripheral = discovered[id.peripheral]?.peripheral ?? manager.retrievePeripherals(withIdentifiers: [id.peripheral]).first else {
				let reason: ConnectionError.Reason = manager.state == .poweredOn ? .deviceUnavailable : availability
				sender.yield(.event(.ended(id, failure: ConnectionError(reason, progress: .initiating))))
				return
			}
			let session = BLEPeripheralSession(
				id: id,
				service: service,
				peripheral: peripheral,
				queue: queue,
				sender: sender
			)
			sessions[id.peripheral] = session
			peripheral.delegate = session
			session.report(.establishing)
			manager.connect(peripheral, options: nil)
		case .rediscover(let id):
			link(id)?.discoverService()
		case .disconnect(let id):
			guard let session = sessions[id.peripheral], session.id == id else { return }
			session.closing = true
			manager.cancelPeripheralConnection(session.peripheral)
		case .read(let id, let address):
			if link(id)?.read(address) != true {
				sender.yield(.event(.valueFailed(id, address, .rejected)))
			}
		case .notifications(let id, let address, let policy):
			guard let session = link(id) else {
				sender.yield(.event(.notificationState(id, address, .failed(.rejected))))
				return
			}
			session.notify(address, policy: policy)
		case .write(let id, let write):
			if let session = link(id) {
				session.send(write)
			} else {
				sender.yield(.event(.writeFinished(id, id: write.id, outcome: .notSent(.disconnected))))
			}
		}
	}

	private func link(_ id: BLESessionID) -> BLEPeripheralSession? {
		guard let session = sessions[id.peripheral], session.id == id, !session.closing else { return nil }
		return session
	}

	private var availability: ConnectionError.Reason {
		manager.state == .unauthorized ? .permissionDenied : .unavailable
	}

	private func reportRadio() {
		let state: BLERadioState = manager.state == .poweredOn && !CBCentralManager.authorization.canStartScan
			? .permissionDenied : BLERadioState(manager.state, scanning: manager.isScanning)
		sender.yield(.event(.radio(state)))
	}

	private func resumeScan() {
		defer { reportRadio() }
		guard let scan, manager.state == .poweredOn, !manager.isScanning,
			CBCentralManager.authorization.canStartScan else { return }
		let ids = scan.services.map { CBUUID(data: $0.bytes) }
		manager.scanForPeripherals(withServices: ids.isEmpty ? nil : ids)
	}

	func centralManagerDidUpdateState(_ central: CBCentralManager) {
		dispatchPrecondition(condition: .onQueue(queue))
		if central.state == .poweredOn {
			resumeScan()
		} else {
			reportRadio()
			discovered.removeAll()
			for session in Array(sessions.values) {
				end(session.peripheral, error: nil, availability: availability)
			}
		}
	}

	func centralManager(
		_ central: CBCentralManager,
		didDiscover peripheral: CBPeripheral,
		advertisementData: [String: Any],
		rssi RSSI: NSNumber
	) {
		dispatchPrecondition(condition: .onQueue(queue))
		guard let scan else { return }
		let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
		// A later report can carry a name without repeating the service list.
		let match = scan.services.first { candidate in
			services.contains { BLEUUID.canonical($0.data) == BLEUUID.canonical(candidate.bytes) }
		} ?? discovered[peripheral.identifier]?.service
		guard let match else { return }
		discovered[peripheral.identifier] = (peripheral, match)
		sender.yield(.event(.discovered(
			scan.id,
			peripheral: peripheral.identifier,
			service: match,
			advertisedName: advertisementData[CBAdvertisementDataLocalNameKey] as? String,
			peripheralName: peripheral.name
		)))
	}

	func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
		dispatchPrecondition(condition: .onQueue(queue))
		guard let session = sessions[peripheral.identifier], session.peripheral === peripheral,
			!session.closing else {
			central.cancelPeripheralConnection(peripheral)
			return
		}
		session.reportName(peripheral)
		session.discoverService()
	}

	func centralManager(
		_ central: CBCentralManager,
		didFailToConnect peripheral: CBPeripheral,
		error: Error?
	) {
		end(peripheral, error: error)
	}

	func centralManager(
		_ central: CBCentralManager,
		didDisconnectPeripheral peripheral: CBPeripheral,
		error: Error?
	) {
		end(peripheral, error: error)
	}

	private func end(
		_ peripheral: CBPeripheral,
		error: Error?,
		availability: ConnectionError.Reason? = nil
	) {
		dispatchPrecondition(condition: .onQueue(queue))
		guard let session = sessions[peripheral.identifier], session.peripheral === peripheral else { return }
		sessions.removeValue(forKey: peripheral.identifier)
		peripheral.delegate = nil
		let failure = session.lifecycle.terminalFailure(
			error,
			availability: availability,
			closing: session.closing
		)
		sender.yield(.event(.ended(session.id, failure: failure)))
	}

	func discardWaitingWrite(_ write: BLEWrite, in session: BLESessionID) {
		dispatchPrecondition(condition: .onQueue(queue))
		link(session)?.discardWaitingWrite(write)
	}

	func shutdown() {
		dispatchPrecondition(condition: .onQueue(queue))
		manager.delegate = nil
		discovered.removeAll()
		if manager.isScanning { manager.stopScan() }
		for session in sessions.values {
			session.peripheral.delegate = nil
			if !session.closing { manager.cancelPeripheralConnection(session.peripheral) }
		}
		sessions.removeAll()
	}
}
