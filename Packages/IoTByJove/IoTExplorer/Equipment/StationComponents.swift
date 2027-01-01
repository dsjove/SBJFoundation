import Foundation
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJLocalization
import SBJStructure

/// The station's physical capabilities, recreated for each connection.
@MainActor
@SBJStructure(structuralEquivalence: false)
struct StationComponents {
	let matrix: ArduinoDisplay
	let rfid: ArduinoRFIDReader
	let powerFunctions: PFBLETransmitter?
	let docking: DockingFeedback
	@SBJExclude let registration: ArduinoRFIDRegistry
	private static let matrixNomenclature = SBJNomenclature(title: "Display", summary: "Live LED matrix.")
	private static let rfidNomenclature = SBJNomenclature(title: "RFID reader", summary: "Current reader observations, not connection evidence.")
	private static let dockingNomenclature = SBJNomenclature(title: "Docking", summary: "Observed docking sensor state.")
	@SBJExclude var displayAndReader: DisplayAndReader { .init(matrix: matrix, rfid: rfid) }
	@SBJExclude var powerAndDocking: PowerAndDocking { .init(powerFunctions: powerFunctions, docking: docking) }
}

/// Logical groupings are ordinary Swift types, not runtime role switches.
@MainActor
@SBJStructure(structuralEquivalence: false)
struct DisplayAndReader {
	let matrix: ArduinoDisplay
	let rfid: ArduinoRFIDReader
}

@MainActor
@SBJStructure(structuralEquivalence: false)
struct PowerAndDocking {
	let powerFunctions: PFBLETransmitter?
	let docking: DockingFeedback
}

@MainActor
extension StationComponents {
	static func session(
		device: BLEDevice,
		storage: ExplorerStorage,
		station: FacilityRegistryBinding,
		powerFunctions: DeviceAddress? = nil
	) -> BLEComponentSession<Self> {
		return BLEComponentSession(device: device) { scope in
			let device = scope.device
			let registration = scope.own(ArduinoRFIDRegistry(device: device)) { $0.invalidate() }
			var lastEntries: ArduinoRFIDTable?
			#if DEBUG
			var lastPublicationTrace: String?
			let trace: @MainActor (String) -> Void = { message in
				guard message != lastPublicationTrace else { return }
				lastPublicationTrace = message
				print("[RFID registry] Station \(station.facility): \(message)")
			}
			#endif
			let update: @MainActor () -> Void = { [weak device] in
				guard let device, device.connectionState == .connected,
					let entries = storage.stationRegistrations(for: station) else {
					#if DEBUG
					if device?.connectionState != .connected { trace("Not connected") }
					else if !storage.stationAuthorized(station) { trace("Not authorized to publish") }
					else { trace("Waiting for durable installation projection") }
					#endif
					lastEntries = nil
					registration.setReady(false)
					return
				}
				guard lastEntries != entries else { return }
				lastEntries = entries
				#if DEBUG
				trace("Publishing durable projection: \(entries.entries.count) RFID tags")
				#endif
				registration.replace(with: entries.entries, idleLogo: entries.idleLogo)
				registration.setReady(true)
			}
			let observer = storage.observeRegistrations(update)
			scope.onRelease { observer.cancel() }
			// The device marks readiness only after characteristic discovery.
			let matrix = scope.matrix()
			scope.onConnection { state in
				if state == .connected {
					#if DEBUG && !os(watchOS)
					storage.seedDebugStation(station)
					#endif
					update()
				} else { lastEntries = nil; registration.setReady(false) }
				if state != .connected { matrix.resetRequests() }
			}
			return StationComponents(
				matrix: matrix,
				rfid: scope.arduinoRFID(),
				powerFunctions: powerFunctions.map { scope.powerFunctions(at: $0) },
				docking: scope.docking(
					at: .init(component: JoveComponent.system, category: JoveCategory.power, channel: PropertyChannel.feedback),
					decode: DockingState.init(rawValue:)
				),
				registration: registration
			)
		}
	}
}
