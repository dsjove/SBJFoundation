import Foundation
import SwiftUI
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJLocalization

extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	/// One installed Arduino station, with a single logical facility by default.
	static func explorerStation(storage: ExplorerStorage) -> Self {
		return .init(BLEServiceIdentity(
			baseAddress: DeviceAddress(),
			// Fixed namespace of the deployed docking-station firmware.
			identifier: Data([0x54, 0x72, 0x61, 0x69, 0x6E, 0x20, 0x53, 0x74, 0x61, 0x74, 0x69, 0x6F]),
			name: "Docking Station"
		)) { device in
			let session = StationComponents.session(device: device, locations: storage.locations)
			session.facility(icon: .arduino, report: { .init(reader: $0.rfid, device: device) })
				.presentedComponents { components, context in
					Button(IoTNomenclature.iotDisconnect.title, action: context.disconnect)
					ArduinoMatrixControls(display: components.matrix, context: context)
					DockingStatusView(docking: components.docking)
				} report: { components, context in
					RFIDTagAssignmentView(
						reader: components.rfid,
						device: device,
						locations: storage.locations,
						repository: context.repository,
						eligible: { $0.facility is CircuitCubeFacility },
						didChange: storage.saveTags
					)
					ArduinoDisplayView(display: components.matrix)
					DockingStatusView(docking: components.docking)
				}
		}
	}
}
