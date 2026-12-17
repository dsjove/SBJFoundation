import SwiftUI
import IoTByJove
import SBJLocalization

struct DeviceBrowser<Device: Identifiable>: View {
	let devices: [Device]
	let scanning: Bool
	let name: (Device) -> String
	let toggleScan: () -> Void
	let connect: (Device) -> Void

	var body: some View {
		VStack(spacing: 16) {
			let scan = scanning ? IoTNomenclature.iotPauseScan : IoTNomenclature.iotScan
			Button(scan.title, action: toggleScan)
				.accessibility(scan)
			if devices.isEmpty {
				Text(scanning ? "Check Bluetooth access and turn on your device." : "Scan paused")
					.foregroundStyle(.secondary)
			}
			ForEach(devices) { device in
				Button {
					connect(device)
				} label: {
					VStack {
						Text(name(device))
						Text("\(IoTNomenclature.iotConnect.title) · \(String(describing: device.id).prefix(6))")
							.font(.caption)
					}
					.frame(maxWidth: .infinity)
				}
			}
		}
	}
}
