import SwiftUI
import SBJGauge
import SBJLocalization

/// Power control styling. SBJGauge owns the gesture and value conversion.
struct PowerScrub: View {
	let info: SBJNomenclature
	@Binding var value: Double
	let range: ClosedRange<Double>

	var body: some View {
		let directional = range.lowerBound < 0 && range.upperBound > 0
		return SBJGauge.ScrubView(
			value: value,
			range: range,
			increment: 1,
			minMaxSplit: directional ? 0 : nil,
			gradient: !directional,
			thumbColor: Color.primary,
			minTrackColor: directional ? .orange : Color.secondary.opacity(0.35),
			maxTrackColor: directional ? .blue : .yellow
		) { proposal in
			if proposal != value { value = proposal }
		}
		.frame(height: 26)
		.accessibility(info)
		.accessibilityValue(Text(value.powerPercentage))
	}
}
