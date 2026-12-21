//
//  BLEClient.swift
//  IoTByJove
//
//  Created by David Giovannini on 6/30/21.
//

import Foundation
import Observation
import SBJStructure
import SBJLocalization

@MainActor
@Observable
@SBJStructure
public final class BLEClient: DeviceScanner {
	@SBJExcludeFromStructuralEquivalence
	private let discovery: BLEDiscovery
	private let services: [BLEServiceIdentity]
	private let hardwareNames: [BLEServiceIdentity: String]
	@SBJExcludeFromStructuralEquivalence
	private var known: [UUID: BLEDevice] = [:]
	private var scanRequested = false
	private var closed = false

	public static let radioStateNomenclature = IoTNomenclature.iotBleRadio
	public private(set) var radioState: BLERadioState = .initializing
	public static let scanningNomenclature = SBJNomenclature(title: "Scanning requested", summary: "Changing this value requests or pauses discovery.")
	public static let devicesNomenclature = SBJNomenclature(title: "Discovered devices", summary: "Current observable discovery inventory.")

	public private(set) var devices: [BLEDevice] = []

	public convenience init(services: [BLEServiceIdentity], hardwareNames: [BLEServiceIdentity: String] = [:]) {
		self.init(services: services, hardwareNames: hardwareNames, transport: { BLERadio(queue: $0, sender: $1) })
	}

	init(
		services: [BLEServiceIdentity],
		hardwareNames: [BLEServiceIdentity: String],
		transport: @escaping BLETransportFactory
	) {
		discovery = BLEDiscovery(
			services: services.map { BLEServiceID($0) },
			transport: transport
		)
		self.services = services
		self.hardwareNames = hardwareNames
		discovery.receive = { [weak self] in self?.receive($0) }
	}

	isolated deinit {
		discovery.port.finish()
		for device in known.values { device.detachRadio() }
	}

	private func receive(_ output: BLECentralOutput) {
		switch output {
		case .publish(.radio(let state)):
			radioState = state
		case .publish(.discovered(_, let id, let identity, let advertised, let peripheral)):
			guard let service = services.first(where: { BLEServiceID($0) == identity }) else { return }
			if let device = known[id] {
				device.updateNames(advertised: advertised, peripheral: peripheral)
				return
			}
			let device = BLEDevice(
				name: advertised,
				deviceID: id,
				service: service,
				hardwareName: DeviceNames.usable(peripheral) ?? hardwareNames[service],
				port: discovery.port
			)
			device.updateNames(advertised: nil, peripheral: peripheral)
			upsertKnown(device, for: id)
		case .publish(.nameChanged(let id, _)), .publish(.progress(let id, _)), .publish(.ready(let id, _)), .publish(.ended(let id, _)),
			.publish(.valueFailed(let id, _, _)), .rejected(.read(let id, _), _),
			.publish(.value(let id, _, _)), .publish(.invalidated(let id, _)),
			.publish(.writeFinished(let id, _, _)), .publish(.notificationState(let id, _, _)),
			.rejected(.notifications(let id, _, _), _),
			.rejected(.connect(let id, _), _), .rejected(.write(let id, _), _):
			known[id.peripheral]?.receive(output, for: id)
		default:
			break
		}
	}

	public var scanning: Bool {
		get { scanRequested }
		set {
			guard !closed, scanRequested != newValue else { return }
			scanRequested = newValue
			discovery.setScanning(newValue)
		}
	}

	/// Terminal shutdown. Invalidate all retained device handles and wait for
	/// the old central and radio to tear down before creating a replacement.
	/// Unlike pausing discovery, this discards the entire discovery inventory.
	public func shutdown() async {
		if !closed {
			scanning = false
			closed = true
			discovery.receive = nil
			let previous = Array(known.values)
			known.removeAll()
			devices = []
			for device in previous {
				device.nameDidChange = nil
				device.disconnect()
				device.detachRadio()
			}
		}
		await discovery.finish()
	}

	public func removeDevice(_ device: BLEDevice) {
		guard known[device.id] === device else { return }
		device.nameDidChange = nil
		known.removeValue(forKey: device.id)
		device.disconnect()
		device.detachRadio()
		publishDevices()
	}

	private func publishDevices() {
		devices = known.values.sorted {
			if $0.name == $1.name { return $0.id.uuidString < $1.id.uuidString }
			return $0.name < $1.name
		}
	}

	private func upsertKnown(_ device: BLEDevice, for id: UUID) {
		device.nameDidChange = { [weak self] in self?.publishDevices() }
		known[id] = device
		publishDevices()
	}
}
