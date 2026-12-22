import SwiftUI
import IoTByJove
import IoTVendors

/// Read-only calibration report for a direct Jove controller.
@MainActor
public struct JoveControllerCalibrationReport: View {
	private let facility: JoveControllerFacility

	public init(facility: JoveControllerFacility) { self.facility = facility }

	public var body: some View {
		if let motor = facility.components?.motor {
			Text("Idle requested: \(facility.requestedIdlePercent?.powerPercentage ?? "Unknown")")
			Text("Idle register: \(motor.calibration.reported.map { String($0) } ?? "Unknown")")
			if let result = facility.calibrationDelivery {
				Text("Calibration delivery: \(result.presentedValue)")
			}
		}
	}
}
