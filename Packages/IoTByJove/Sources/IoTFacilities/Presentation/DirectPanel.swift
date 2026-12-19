import IoTByJove
import IoTVendors
import SBJLocalization
import SwiftUI

@MainActor
public struct DirectPanel: View {
	private let facility: JoveBLEFacility
	private let disconnect: (() -> Void)?
	public init(facility: JoveBLEFacility, disconnect: (() -> Void)? = nil) {
		self.facility = facility
		self.disconnect = disconnect
	}

	public var body: some View {
		PowerPanel(disconnect: disconnect, outputs: facility.outputs,
			icon: facility.icon, connectionState: facility.device.connectionState,
			idleOverride: facility.motor == nil ? nil : Binding(get: { facility.idleControl }, set: { _ = facility.requestIdlePercent($0) }),
			idleOverrideEnabled: facility.canWrite(facility.motor?.calibration.controlAddress),
			allOff: facility.fullStop)
		if let lights = facility.lighting {
			CalibrationEditor(title: "Light calibration", register: lights.calibration, scale: 255,
				enabled: facility.canWrite(lights.calibration.controlAddress), draft: 100)
		}
	}
}

private struct CalibrationEditor: View {
	let title: String
	let register: JoveRegister<UInt8>
	let scale: Double
	let enabled: Bool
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
				guard enabled, (0...100).contains(draft) else { return }
				register.send(UInt8(draft * scale / 100)) { status = $0.presentedValue }
			}
			.disabled(!enabled)
			Text(status).font(.caption)
		}
		.onChange(of: register.reported, initial: true) { _, value in
			if let value { draft = min(100, Double(value) * 100 / scale) }
		}
	}
}

@MainActor
public struct MatrixPanel: View {
	private let display: ArduinoDisplay
	public init(display: ArduinoDisplay) { self.display = display }
	@State private var draft = ArduinoR4Matrix()
	@State private var status = ""

	public var body: some View {
		VStack {
			Text("Matrix display").font(.headline)
			ArduinoMatrixEditor(frame: $draft).frame(maxWidth: 480)
			HStack {
				Button("Clear") { draft.fill() }
				Button("Invert") { draft.fill(.toggle) }
				Button("Shift") { draft.scroll() }
			}
			if let reported = display.frame.reported {
				Button("Load reported frame") { draft = reported }
			}
			Button("Apply") { display.frame.send(draft) { status = $0.presentedValue } }
			Text(status).font(.caption)
		}
	}
}
