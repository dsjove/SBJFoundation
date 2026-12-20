import Foundation
import Observation
import IoTByJove
import IoTFacilities

/// Retained connection state, independent of whether its controls are selected.
@MainActor
@Observable
final class DeviceSelection {
	enum Phase {
		case open
		case stopping
		case releasing(String)
	}

	let entry: FacilityEntry
	let device: BLEDevice
	let cube: CubeSession?
	var phase: Phase = .open

	init(entry: FacilityEntry, facility: any BLEFacility) {
		self.entry = entry
		device = facility.device
		cube = (facility as? CubeFacility)?.session
	}

	var closing: Bool {
		if case .open = phase { return false }
		return true
	}

	var available: Bool {
		!closing && (cube?.available ?? (device.connectionState == .connected))
	}
}
