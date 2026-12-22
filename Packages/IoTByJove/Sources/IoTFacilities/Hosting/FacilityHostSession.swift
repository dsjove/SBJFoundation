import Foundation
import Observation
import IoTByJove

/// Retained connection state, independent of whether its controls are selected.
@MainActor
@Observable
public final class FacilityHostSession {
	enum Phase {
		case open
		case stopping
		case releasing(String)
	}

	public let entry: FacilityEntry
	var phase: Phase = .open

	init(entry: FacilityEntry) {
		self.entry = entry
	}

	public var closing: Bool {
		if case .open = phase { return false }
		return true
	}

	public var available: Bool {
		!closing && entry.isActive && !entry.isRemoved && entry.facility.canOperate
	}
}
