//
//  ScrubView.swift
//  SBJGauge
//
//  Created by David Giovannini on 12/15/22.
//

import SwiftUI

/// A slider-like control intended for continuous numeric input.
///
/// Unlike `Slider`, `ScrubView` supports a split track, optional stepping,
/// optional auto-centering, and custom track colors.
@MainActor
public struct ScrubView: View {
	private let value: Double
	private let range: ClosedRange<Double>
	private let increment: Double?
	private let autoCentering: Double?
	private let minMaxSplit: Double?
	private let gradient: Bool
	private let thumbColor: Color
	private let minTrackColor: Color
	private let maxTrackColor: Color
	private let change: (Double) -> Void

	@Environment(\.isFocused) private var isFocused
	@Environment(\.isEnabled) private var isEnabled

	public init(
		value: Double = 0.0,
		range: ClosedRange<Double> = 0.0...1.0,
		increment: Double? = nil,
		autoCentering: Double? = nil,
		minMaxSplit: Double? = nil,
		gradient: Bool = false,
		thumbColor: Color = .sbjGauge("ScrubView/Thumb"),
		minTrackColor: Color = .sbjGauge("Power/SpanNegBackground"),
		maxTrackColor: Color = .sbjGauge("Power/SpanPosBackground"),
		change: @escaping (Double) -> Void = { _ in }
	) {
		self.value = range.clamp(value)
		self.range = range
		self.increment = increment
		self.autoCentering = autoCentering
		self.minMaxSplit = minMaxSplit
		self.gradient = gradient
		self.thumbColor = thumbColor
		self.minTrackColor = minTrackColor
		self.maxTrackColor = maxTrackColor
		self.change = change
	}

	public var body: some View {
		GeometryReader { geometry in
			let metrics = Metrics(size: geometry.size, range: range)

			ZStack {
				track(metrics)
				thumb(metrics)
			}
			.contentShape(Rectangle())
#if !os(tvOS)
			.gesture(
				DragGesture(minimumDistance: 0)
					.onChanged { drag in
						guard isEnabled else { return }
						change(proposedValue(at: drag.location.x, metrics: metrics))
					}
					.onEnded { _ in
						if isEnabled, let autoCentering {
							change(range.clamp(autoCentering))
						}
					}
			)
#endif
		}
		.accessibilityElement(children: .ignore)
		.accessibilityValue(Text(value.formatted()))
#if !os(tvOS)
		.accessibilityAdjustableAction { direction in
			switch direction {
			case .increment: adjust(1)
			case .decrement: adjust(-1)
			@unknown default: break
			}
		}
#endif
#if os(tvOS) || os(macOS)
		.focusable(isEnabled)
		.onMoveCommand { direction in
			switch direction {
			case .left: adjust(-1)
			case .right: adjust(1)
			default: break
			}
		}
#endif
	}

	private func adjust(_ direction: Double) {
		guard isEnabled else { return }
		let step = increment.flatMap { $0 > 0 && $0.isFinite ? $0 : nil }
			?? (range.upperBound - range.lowerBound) / 100
		change(range.clamp(value + direction * step))
	}

	@ViewBuilder
	private func track(_ metrics: Metrics) -> some View {
		if gradient {
			RoundedRectangle(cornerRadius: metrics.railHeight * 0.5)
				.fill(
					isEnabled
					? AnyShapeStyle(
						LinearGradient(
							colors: [minTrackColor, maxTrackColor],
							startPoint: .leading,
							endPoint: .trailing
						)
					)
					: AnyShapeStyle(Color.clear)
				)
				.overlay {
					RoundedRectangle(cornerRadius: metrics.railHeight * 0.5)
						.stroke(thumbColor, lineWidth: 0.5)
				}
				.frame(width: metrics.width, height: metrics.railHeight)
		} else {
			let split = metrics.position(for: minMaxSplit ?? value)

			ZStack {
				HStack(spacing: 0) {
					RoundedRectangle(cornerRadius: metrics.railHeight * 0.5)
						.fill(isEnabled ? minTrackColor : .clear)
						.overlay {
							RoundedRectangle(cornerRadius: metrics.railHeight * 0.5)
								.stroke(thumbColor, lineWidth: 0.5)
						}
						.frame(width: split, height: metrics.railHeight)
					Spacer(minLength: 0)
				}

				HStack(spacing: 0) {
					Spacer(minLength: 0)
					RoundedRectangle(cornerRadius: metrics.railHeight * 0.5)
						.fill(isEnabled ? maxTrackColor : .clear)
						.overlay {
							RoundedRectangle(cornerRadius: metrics.railHeight * 0.5)
								.stroke(thumbColor, lineWidth: 0.5)
						}
						.frame(width: metrics.width - split, height: metrics.railHeight)
				}
			}
		}
	}

	private func thumb(_ metrics: Metrics) -> some View {
		HStack(spacing: 0) {
			RoundedRectangle(cornerRadius: metrics.thumbWidth * 0.5)
				.frame(width: metrics.thumbWidth)
				.foregroundStyle(thumbColor)
				.offset(x: metrics.position(for: value) - metrics.thumbWidth * 0.5)
				.shadow(radius: isFocused || isEnabled ? metrics.thumbWidth * 0.5 : 0)
			Spacer(minLength: 0)
		}
	}

	private func proposedValue(at location: Double, metrics: Metrics) -> Double {
		guard metrics.positionLength > 0, metrics.valueLength > 0 else {
			return value
		}
		let fraction = (location - metrics.minimumPosition) / metrics.positionLength
		return ScrubScale(range: range, increment: increment).value(at: fraction)
	}

	private struct Metrics {
		let width: Double
		let railHeight: Double
		let thumbWidth: Double
		let minimumPosition: Double
		let maximumPosition: Double
		let positionLength: Double
		let valueLength: Double
		let range: ClosedRange<Double>

		init(size: CGSize, range: ClosedRange<Double>) {
			width = size.width
			railHeight = size.height * 0.25
			thumbWidth = min(size.height, size.width * 0.97)

			let inset = width * 0.015
			minimumPosition = inset + thumbWidth * 0.5
			maximumPosition = max(minimumPosition, width - minimumPosition)
			positionLength = maximumPosition - minimumPosition
			valueLength = range.upperBound - range.lowerBound
			self.range = range
		}

		func position(for value: Double) -> Double {
			guard valueLength > 0 else { return minimumPosition }
			let safeValue = range.clamp(value)
			let normalized = range.norm(safeValue)
			return minimumPosition + normalized * positionLength
		}
	}
}

struct ScrubScale {
	let range: ClosedRange<Double>
	let increment: Double?

	func value(at fraction: Double) -> Double {
		guard fraction > 0 else { return range.lowerBound }
		guard fraction < 1 else { return range.upperBound }
		let raw = range.value(fraction)
		guard let increment, increment.isFinite, increment > 0 else { return raw }
		let steps = ((raw - range.lowerBound) / increment).rounded()
		guard steps.isFinite else { return raw }
		return range.clamp(range.lowerBound + steps * increment)
	}
}

@MainActor
private struct ScrubPreviewView: View {
	@State private var value = 0.3333

	var body: some View {
		ScrubView(value: value, increment: 0.1) { value = $0 }
	}
}

#Preview {
	ScrubPreviewView().frame(height: 44)
}
