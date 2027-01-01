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
				.presented { facility, context in
					JoveControllerControls(facility: facility, context: context)
					JoveControllerCalibrationReport(facility: facility)
				}
		}
	}
}
