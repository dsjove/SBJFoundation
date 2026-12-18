//
//  CircleTextView.swift
//  SBJGauge
//
//  Created by David Giovannini on 12/12/22.
//  Inspired by: https://github.com/viettrungphan/SwiftUIGeometryPractice

import Foundation
import SwiftUI

/**
 * CircleTextView renders a sequence of variable-width views along an arc.
 * Variable widths are accounted for.
 * Text kerning is not accounted for.
 */
@MainActor
public struct CircleTextView<S: Sequence, Content: View>: View {
	private let sequence: [S.Element]
	private let offset: Angle

	private let alignment: Double //0 ... 1

	private let clip360: Bool

	private let maxWidth: Angle?

	private let view: (Int, S.Element) ->Content

	@State private var textSizes: [Int:CGSize] = [:]

	public init(
		sequence: S,
		offset: Angle = .init(),
		alignment: Double = 0.5,
		clip360: Bool = true,
		maxWidth: Angle? = nil,
		@ViewBuilder view: @escaping (Int, S.Element) -> Content
	) {
		self.sequence = Array(sequence)
		self.offset = offset
		self.alignment = alignment
		self.clip360 = clip360
		self.maxWidth = maxWidth
		self.view = view
	}

	public var body: some View {
		GeometryReader { geometry in
			let diameter = min(geometry.size.width, geometry.size.height)
			let radius = diameter / 2.0
			let angles = positions(radius: radius)
			let lastAngle = angles.last?.end ?? .zero
			ZStack {
				ForEach(Array(sequence.enumerated()), id: \.offset) { (offset, element) in
					let position = angles[offset]
					let clipped = clip360 && position.end > .degrees(360)
					VStack {
						view(offset, element)
							.background(Sizeable())
							.onPreferenceChange(SizePreferenceKey.self) { [sizes = $textSizes] size in
								sizes.wrappedValue[offset] = size
							}
						Spacer()
					}
					.frame(width: diameter, height: diameter)
					.rotationEffect(position.center)
					.opacity(clipped ? 0 : 1)
					.allowsHitTesting(!clipped)
					.accessibilityHidden(clipped)
				}
			}
			.rotationEffect(-lastAngle * self.alignment + self.offset)
			.opacity(maxWidth.map { lastAngle.degrees > 0 ? min(1, max(0, $0.degrees / lastAngle.degrees)) : 1 } ?? 1.0)
		}
		.aspectRatio(1.0, contentMode: .fit)
	}

	private func positions(radius: Double) -> [(center: Angle, end: Angle)] {
		let height = sequence.indices.compactMap { textSizes[$0]?.height }.max() ?? 0
		let baseline = max(1, radius - height)
		var end = 0.0
		return sequence.indices.map { index in
			let width = (textSizes[index]?.width ?? 0) / baseline
			end += width
			return (.radians(end - width / 2), .radians(end))
		}
	}
}

public extension CircleTextView where S: StringProtocol {
	init(
		string: S,
		offset: Angle = .init(),
		alignment: Double = 0.5,
		clip360: Bool = true,
		maxWidth: Angle? = nil,
		@ViewBuilder view: @escaping (Int, S.Element) -> Content = {Text(String($1))}
	) {
		self.init(
			sequence: string,
			offset: offset,
			alignment: alignment,
			clip360: clip360,
			maxWidth: maxWidth,
			view: view)
	}
}

public extension CircleTextView where S == String {
	init<D: CustomStringConvertible>(
		convertable: D,
		offset: Angle = .init(),
		alignment: Double = 0.5,
		clip360: Bool = true,
		maxWidth: Angle? = nil,
		@ViewBuilder view: @escaping (Int, S.Element) -> Content = {Text(String($1))}
	) {
		self.init(
			string: convertable.description,
			offset: offset,
			alignment: alignment,
			clip360: clip360,
			maxWidth: maxWidth,
			view: view)
	}
}

private struct SizePreferenceKey: PreferenceKey {
	typealias Value = CGSize

	static var defaultValue: CGSize { .zero }

	static func reduce(value: inout Value, nextValue: () -> Value) {
		value = nextValue()
	}
}

@MainActor
private struct Sizeable: View {
	var body: some View {
		GeometryReader { geometry in
			Color.clear
				.preference(key: SizePreferenceKey.self, value: geometry.size)
		}
	}
}

@MainActor
fileprivate struct CircleTextPreviewView<S: Sequence>: View {
	let text: S

	var body: some View {
		TimelineView(.periodic(from: .now, by: 0.5)) { context in
			let step = floor(context.date.timeIntervalSinceReferenceDate / 0.5)
			let offset = Angle.degrees(-10 * step)

			CircleTextView(
				sequence: text,
				offset: offset,
				alignment: 0.0,
				clip360: true) {
					Text(String(describing: $1))
						.border(Color.green, width: 1)
				}
				.font(.title2)
				.bold(true)
				.italic(true)
				.frame(width: 200)
				.border(Color.green, width: 3)
				.animation(.linear(duration: 0.5), value: offset)
		}
	}
}

#Preview {
	CircleTextPreviewView(text: "The quick brown fox jumps over the lazy dog.")

	CircleTextPreviewView(text: 0...30)
}
