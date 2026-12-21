import SwiftUI
import SBJGauge

/// Shows the requested percentage. Measured feedback is shown separately.
@MainActor
struct PowerGauge: View {
	private let value: Double
	private let range: ClosedRange<Double>
	private let idle: Double
	private let indicators: GaugeIndicators?

	init(
		value: Double,
		range: ClosedRange<Double>,
		idle: Double,
		indicators: GaugeIndicators?
	) {
		self.value = value
		self.range = range
		self.idle = idle
		self.indicators = indicators
	}

	private var motor: Bool { range.lowerBound < 0 }

	private var model: StandardModel {
		if motor {
			return StandardModel(power: value / 100, idle: idle / 100)
		}
		var light = StandardModel(value: value, range: range)
		light.angles = .degrees(210)...(.degrees(510))
		return light
	}

	private var tint: Color {
		if !motor { return .yellow }
		if value == 0 || abs(value) < idle { return .secondary }
		return value < 0 ? .orange : .blue
	}

	private var state: LocalizedStringKey {
		if !motor { return value == 0 ? "Off" : "Brightness" }
		if value == 0 || abs(value) < idle { return "Idle" }
		return value < 0 ? "Reverse" : "Forward"
	}

	var body: some View {
		let dial = model
		let zero = dial.angle(value: 0)
		let position = dial.needle().angle
		Standard.GeometryView { geometry in
			Standard.SpanView(
				geom: geometry,
				label: nil,
				angles: dial.angles,
				radius: 0.96,
				width: 0.09,
				cap: .round,
				color: Color.secondary.opacity(0.22)
			)
			if motor && idle > 0 {
				let threshold = min(100, idle)
				Standard.SpanView(
					geom: geometry,
					label: nil,
					angles: dial.angle(value: -threshold)...dial.angle(value: threshold),
					radius: 0.96,
					width: 0.09,
					cap: .round,
					color: .yellow.opacity(0.42)
				)
			}
			Standard.SpanView(
				geom: geometry,
				label: nil,
				angles: min(zero, position)...max(zero, position),
				radius: 0.96,
				width: 0.09,
				color: tint
			)
			Standard.RadialTickView(
				geometry,
				dial,
				TickSequence<Double>(motor ? 5 : 2.5, ends: .closed),
				radius: 0.82
			) { mark in
				let major = mark.idx.isMultiple(of: 5)
				Standard.TickLineView(
					geom: geometry,
					width: major ? 0.012 : 0.006,
					length: major ? 0.095 : 0.045,
					color: Color.primary.opacity(major ? 0.8 : 0.35)
				)
			}
			Circle()
				.fill(tint)
				.overlay(Circle().stroke(Color.primary, lineWidth: 1))
				.frame(width: geometry.width(0.075), height: geometry.width(0.075))
				.offset(y: -geometry.radius(0.915))
				.rotationEffect(position)
			VStack(spacing: 2) {
				if let indicators { GaugeIndicatorsView(indicators: indicators, size: geometry.width(1)) }
				Text(value.powerPercentage)
					.font(.system(size: geometry.width(indicators == nil ? 0.17 : 0.13), weight: .semibold, design: .rounded))
					.monospacedDigit()
				Text(state)
					.font(.system(size: geometry.width(indicators == nil ? 0.085 : 0.07), weight: .medium))
					.foregroundStyle(.secondary)
			}
			.lineLimit(1)
			.minimumScaleFactor(0.6)
			.frame(width: geometry.width(0.64))
		}
		.aspectRatio(1, contentMode: .fit)
	}
}
