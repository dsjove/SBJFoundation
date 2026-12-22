import SwiftUI
import SBJGauge
import SBJLocalization

/// Power control styling. SBJGauge owns the gesture and value conversion.
@MainActor
struct PowerScrub: View {
	private let info: SBJNomenclature
	@Binding private var value: Double
	private let range: ClosedRange<Double>

	init(
		info: SBJNomenclature,
		value: Binding<Double>,
		range: ClosedRange<Double>
	) {
		self.info = info
		_value = value
		self.range = range
	}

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
