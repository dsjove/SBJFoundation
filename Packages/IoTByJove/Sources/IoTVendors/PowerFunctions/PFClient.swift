import Foundation
import IoTByJove
import Observation
import SBJLocalization
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class PFClient<M: PFMeta>: DeviceScanner, RFIDConsumer {
	private let meta: (SampledRFIDDetection) -> M?
	private let transmitter: any PFTransmitter
	private var timeoutTimer: Timer?

	public private(set) var devices: [PFDevice<M>] = []
	public var scanning = false

	public static var devicesNomenclature: SBJNomenclature {
		.init(title: "Discovered receivers", summary: "Receivers identified by configured RFID presence.")
	}
	public static var scanningNomenclature: SBJNomenclature {
		.init(title: "Scanning requested", summary: "Controls whether new RFID sightings are admitted.")
	}

	public init(transmitter: any PFTransmitter, meta: @escaping (SampledRFIDDetection) -> M?) {
		self.meta = meta
		self.transmitter = transmitter

		let interval: TimeInterval = 10
		timeoutTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.pruneTimedOutDevices()
			}
		}
	}

	isolated deinit {
		timeoutTimer?.invalidate()
	}

	public func consumeRFID(_ detection: SampledRFIDDetection) {
		guard scanning, detection.hasContent else { return }

		if let index = devices.firstIndex(where: { $0.info.id == detection.rfid.id }) {
			devices[index].ping()
		} else if let info = meta(detection) {
			devices.append(.init(info: info, transmitter: transmitter))
		}
	}

	private func pruneTimedOutDevices() {
		let now = Date()
		devices.removeAll { $0.hasTimedOut(referenceDate: now) }
	}
}
