#if DEBUG && canImport(SwiftUI) && os(macOS)
import SwiftUI
import SBJGauge

@MainActor
private struct GaugeGallery: View {
	@State private var power = 0.35

	var body: some View {
		VStack {
			Grid {
				GridRow {
					Standard.StandardView(.init(standard: 6))
					SBJGauge.Clock.AnimatedView()
					Colors.ColorsView()
				}
				GridRow {
					Scale.InteractiveView()
					Power.PowerView(.init(power: power, control: 0.5, idle: 0.1))
					UpTo11.InteractiveView()
				}
			}
			Text(power.formatted(.percent))
			ScrubView(
				value: power,
				range: -1...1,
				increment: 0.01,
				minMaxSplit: 0
			) { power = $0 }
			.frame(height: 44)
			.accessibilityLabel("Power")
		}
		.padding()
		.frame(width: 720, height: 580)
	}
}

#Preview("Built-in gauges and scrub input") {
	GaugeGallery()
}

#Preview("Build a partial dial") {
	let model = StandardModel(upTo11: 7)
	Standard.GeometryView { geometry in
		Standard.BackgroundView(geom: geometry)
		Standard.RadialTickView(geometry, model, TickSequence<Double>(1, ends: .closed)) { _ in
			Standard.TickLineView(geom: geometry)
		}
		Standard.NeedleView(geom: geometry)
			.radialRotate(model.needle())
	}
	.frame(width: 320, height: 320)
}
#endif
