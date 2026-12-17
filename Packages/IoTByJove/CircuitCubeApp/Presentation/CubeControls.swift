import SwiftUI
import IoTVendors
import SBJLocalization

private enum Wiring {
	static let motor = SBJNomenclature(
		title: "Motor \(CircuitCube.Port.a.abbreviation)",
		summary: "Motor starts at ±25%."
	)
	static let lights = SBJNomenclature(
		title: "Lights \(CircuitCube.Port.b.abbreviation) + \(CircuitCube.Port.c.abbreviation)"
	)
}

struct CubeControls: View {
	@Binding var motor: Double
	@Binding var lights: Double
	let battery: String
	let readBattery: () -> Void
	let reading: Bool
	let allOff: () -> Void

	private var stop: PowerControl.Stop {
		.init(info: CircuitCubeNomenclature.cubeAllOff, action: allOff)
	}

	var body: some View {
		VStack(spacing: 16) {
			Button(CircuitCubeNomenclature.cubeAllOff.title, action: allOff)
				.accessibility(CircuitCubeNomenclature.cubeAllOff)
				.tint(.red)
			PowerControl(info: Wiring.motor, value: $motor, range: -100...100, stop: stop)
			if let hint = Wiring.motor.summary { Text(hint).font(.caption) }
			PowerControl(info: Wiring.lights, value: $lights, range: 0...100, stop: stop)
			Button(CircuitCubeNomenclature.cubeReadBattery.title, action: readBattery)
				.accessibility(CircuitCubeNomenclature.cubeReadBattery)
				.disabled(reading)
			Text(battery)
				.accessibility(CircuitCubeNomenclature.cubeVoltage)
				.accessibilityValue(Text(battery))
		}
	}
}
