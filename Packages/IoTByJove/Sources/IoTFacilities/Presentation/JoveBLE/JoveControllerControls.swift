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
				outputs: facility.components?.outputs ?? [],
				context: context,
				idleOverride: facility.components?.motor == nil ? nil : Binding(
					get: { facility.idleControl },
					set: {
						guard context.canWrite(facility.components?.motor?.calibration.controlAddress, on: facility.device) else { return }
						_ = facility.requestIdlePercent($0)
					}
				),
				idleOverrideEnabled: context.canWrite(facility.components?.motor?.calibration.controlAddress, on: facility.device)
			)
			if let lights = facility.components?.lighting {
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
	private let title: String
	private let register: JoveRegister<UInt8>
	private let scale: Double
	private let enabled: () -> Bool
	@State private var draft: Double
	@State private var status = ""

	init(
		title: String,
		register: JoveRegister<UInt8>,
		scale: Double,
		enabled: @escaping () -> Bool,
		draft: Double
	) {
		self.title = title
		self.register = register
		self.scale = scale
		self.enabled = enabled
		_draft = State(initialValue: draft)
	}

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

