import IoTByJove
import IoTVendors
import SBJLocalization
import SwiftUI

@MainActor
public struct JoveControllerControls: View {
	private let facility: JoveControllerFacility
	private let context: FacilityViewContext

	public init(facility: JoveControllerFacility, context: FacilityViewContext) {
		self.facility = facility
		self.context = context
	}

	public var body: some View {
		Group {
			PowerPanel(
				outputs: facility.outputs,
				context: context,
				idleOverride: facility.motor == nil ? nil : Binding(
					get: { facility.idleControl },
					set: {
						guard context.canWrite(facility.motor?.calibration.controlAddress, on: facility.device) else { return }
						_ = facility.requestIdlePercent($0)
					}
				),
				idleOverrideEnabled: context.canWrite(facility.motor?.calibration.controlAddress, on: facility.device)
			)
			if let lights = facility.lighting {
				CalibrationEditor(
					title: "Light calibration",
					register: lights.calibration,
					scale: 255,
					enabled: { context.canWrite(lights.calibration.controlAddress, on: facility.device) },
					draft: 100
				)
			}
		}
		.id(facility.sessionID)
	}
}

@MainActor
private struct CalibrationEditor: View {
	let title: String
	let register: JoveRegister<UInt8>
	let scale: Double
	let enabled: () -> Bool
	@State var draft: Double
	@State private var status = ""

	var body: some View {
		VStack {
			Text(title).font(.headline)
			if let value = register.reported {
				Text("Reported: \((Double(value) * 100 / scale).powerPercentage)")
			}
			PowerScrub(info: .init(title: title), value: $draft, range: 0...100)
			Button("Apply \(draft.powerPercentage)") {
				guard enabled(), (0...100).contains(draft) else { return }
				register.send(UInt8(draft * scale / 100)) { status = $0.presentedValue }
			}
			.disabled(!enabled())
			Text(status).font(.caption)
		}
		.onChange(of: register.reported, initial: true) { _, value in
			if let value { draft = min(100, Double(value) * 100 / scale) }
		}
	}
}

