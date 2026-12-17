/// Only the current scan may publish discoveries. Session events remain independent of scanning.
@MainActor
final class BLEDiscovery {
	let port: BLECentralPort
	var receive: (@MainActor (BLECentralOutput) -> Void)?
	private let services: [BLEServiceID]
	private(set) var requested: BLEScanID?
	private var consumer: Task<Void, Never>?

	init(services: [BLEServiceID], transport: BLETransportFactory? = nil) {
		port = BLECentralPort(transport: transport)
		self.services = services
		consumer = Task { [weak self, outputs = port.outputs] in
			for await output in outputs {
				guard let self else { return }
				if case .publish(.discovered(let id, _, _, _, _)) = output, id != self.requested {
					continue
				}
				self.receive?(output)
			}
		}
	}

	func setScanning(_ enabled: Bool) {
		if enabled {
			guard requested == nil else { return }
			let id = BLEScanID()
			if port.submit(.command(.startScan(id, services: services))) {
				requested = id
			}
		} else if let id = requested {
			requested = nil
			_ = port.submit(.command(.stopScan(id)))
		}
	}

	func finish() async {
		port.finish()
		await consumer?.value
	}
}
