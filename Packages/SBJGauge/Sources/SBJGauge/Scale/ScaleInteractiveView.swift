//
//  ScaleInteractiveView.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/18/25.
//

import SwiftUI

public extension Scale {
	@MainActor
	struct InteractiveView: View {
		@State private var model: StandardModel

		public init() {
			_model = State(initialValue: StandardModel(scale: 0))
		}

		public var body: some View {
#if os(tvOS)
			Button {
				withAnimation { model.norm = model.norm == 0 ? 0.95 : 0 }
			} label: {
				ScaleView(model)
			}
#else
			ScaleView(model)
				.contentShape(Rectangle())
				.onLongPressGesture {
					withAnimation(.easeOut(duration: 3.0)) {
						model.norm = 0.95
					}
				} onPressingChanged: { isPressing in
					withAnimation(.easeOut(duration: 3.0)) {
						model.norm = isPressing ? 0.47 : 0
					}
				}
#endif
		}
	}
}

#Preview {
	Scale.InteractiveView()
}
