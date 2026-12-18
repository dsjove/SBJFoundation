//
//  UpTo11InteractiveView.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/16/25.
//

import SwiftUI

public extension UpTo11 {
	@MainActor
	struct InteractiveView: View {
		@State private var model: StandardModel
		@State private var dragStartValue: Double?

		public init() {
			_model = State(initialValue: StandardModel(upTo11: 11))
		}

		public var body: some View {
			UpTo11View(model)
				.overlay {
					GeometryReader { geometry in
						Color.clear
							.contentShape(Circle())
#if !os(tvOS)
							.gesture(
								DragGesture()
									.onChanged { gesture in
										let start = dragStartValue ?? model.value
										if dragStartValue == nil {
											dragStartValue = start
										}

										let dominantTranslation =
											abs(gesture.translation.height) > abs(gesture.translation.width)
											? -gesture.translation.height
											: gesture.translation.width

										guard geometry.size.width > 0 else { return }

										let valueRange = model.range.upperBound - model.range.lowerBound
										let sensitivity = 0.6
										model.value = start
											+ dominantTranslation / geometry.size.width
											* valueRange
											* sensitivity
									}
									.onEnded { _ in
										dragStartValue = nil
									}
							)
#else
							.focusable()
							.onMoveCommand { direction in
								switch direction {
								case .left: model.value -= 1
								case .right: model.value += 1
								default: break
								}
							}
#endif
					}
				}
		}
	}
}

#Preview {
	UpTo11.InteractiveView()
}
