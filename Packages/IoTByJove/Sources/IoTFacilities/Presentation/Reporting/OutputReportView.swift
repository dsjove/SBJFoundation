import SwiftUI
import IoTByJove
import IoTVendors

/// A local read-only report of requested, calibrated and reported values.
@MainActor
public struct OutputReportView: View {
	private let outputs: [OutputStatus]
	private let battery: String

	public init(outputs: [OutputStatus], battery: String) {
		self.outputs = outputs
		self.battery = battery
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			if !battery.isEmpty {
				Text("Battery: \(battery)")
			}
			ForEach(Array(outputs.enumerated()), id: \.offset) { _, output in
				Divider()
				Text(output.name).font(.headline)
				Text("Requested: \(output.requestedPercent.powerPercentage)")
				if let idle = output.idlePercent { Text("Idle: \(idle.powerPercentage)") }
				Text("Calibrated command: \(output.calibratedPercent.powerPercentage)")
				Text("Measured: \(output.measuredPercent?.powerPercentage ?? "Unknown")")
				if let light = output.sensedLightPercent { Text("Light sensor: \(light.powerPercentage)") }
				if let calibration = output.lightCalibrationPercent { Text("Light calibration: \(calibration.powerPercentage)") }
				Text("Delivery: \(output.delivery)")
			}
		}
		.font(.callout)
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
