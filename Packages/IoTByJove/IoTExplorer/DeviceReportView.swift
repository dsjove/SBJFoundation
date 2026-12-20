import IoTFacilities
import SwiftUI
import IoTByJove
import IoTVendors
import SBJLocalization

@MainActor
struct DeviceReportView: View {
	let catalog: SampleCatalog
	let entry: FacilityEntry
	let device: BLEDevice
	let closing: Bool

	var body: some View {
		ScrollView { reportPane.padding(6) }
			.navigationTitle("Device Report")
			.disabled(closing)
	}

	private var reportPane: some View {
		VStack(alignment: .leading, spacing: 6) {
			DeviceIdentityView(device: device, names: entry.names)
			if device.connectionState == .connected, let reader = entry.value as? RFIDStation {
				Divider()
				StationPanel(station: reader, catalog: catalog)
				if let display = reader.display {
					Divider()
					ArduinoDisplayView(display: display)
				}
			}
			if let facility = entry.value as? CubeFacility {
				Divider()
				CubeLocationPanel(facility: facility, catalog: catalog)
			}
			if let status = catalog.system.report(selected: entry.id).status.devices.first(where: { $0.selected }) {
				OutputReportView(outputs: status.requestedOutputs, battery: status.battery)
			}
			if let facility = entry.value as? CubeFacility, let session = facility.session {
				CubePortReportView(wiring: facility.wiring, outputs: session.outputs)
			}
			if let direct = entry.value as? JoveBLEFacility, let motor = direct.motor {
				Text("Idle requested: \(direct.requestedIdlePercent?.powerPercentage ?? "Unknown")")
				Text("Idle register: \(motor.calibration.reported.map { String($0) } ?? "Unknown")")
				if let result = direct.calibrationDelivery {
					Text("Calibration delivery: \(result.presentedValue)")
				}
			}
			Divider()
			CharacteristicInspector(device: device, showsIdentity: false)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
