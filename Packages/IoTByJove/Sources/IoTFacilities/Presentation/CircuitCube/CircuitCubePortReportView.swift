import SwiftUI
import IoTByJove
import IoTVendors

/// Exact intended vendor port values, not hardware measurements.
@MainActor
public struct CircuitCubePortReportView: View {
	private let wiring: CircuitCubeWiring
	private let outputs: [PowerChannel<BLEUARTOutcome>]

	public init(wiring: CircuitCubeWiring, outputs: [PowerChannel<BLEUARTOutcome>]) {
		self.wiring = wiring
		self.outputs = outputs
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			Text("Cube port commands").font(.headline)
			ForEach(Array(zip(wiring.outputs, outputs).enumerated()), id: \.offset) { _, pair in
				let values = pair.0.command(pair.1.role.calibrated(pair.1.requested) ?? 0)
				ForEach(pair.0.ports, id: \.self) { port in
					Text("Port \(port.rawValue.uppercased()): \(values[port] ?? 0)")
				}
			}
		}
		.font(.callout.monospacedDigit())
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
