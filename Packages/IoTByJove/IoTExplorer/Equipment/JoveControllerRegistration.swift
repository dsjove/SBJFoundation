import Foundation
import SwiftUI
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJLocalization

extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	static func explorerController(
		_ service: BLEServiceIdentity,
		motor: Bool,
		relay: Bool
	) -> Self {
		Self(service) { device in
			JoveControllerFacility(device: device, motor: motor, lighting: true, relay: relay)
				.presented(controls: JoveControllerControls.init) { facility, _ in
					JoveControllerCalibrationReport(facility: facility)
				}
		}
	}
}
