//
//  GeometryView.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/1/25.
//

import SwiftUI

private let gaugeCoordinateSpace = "SBJGauge.CoordinateSpace"

public extension Standard {
	/**
	 * SwiftUI builds a composition from inner most view's intrinsic size outward.
	 * The gauge has no intrinsic size, stacks its views and origin is center.
	 * This view sets that up.
	 */
	@MainActor
	struct GeometryView<Content: View>: View {
		@ViewBuilder private let content: (GeometryProxy) -> Content

		public init(@ViewBuilder _ content: @escaping (GeometryProxy) -> Content) {
			self.content = content
		}

		public var body: some View {
			GeometryReader { geometry in
				ZStack {
					content(geometry)
				}
				.coordinateSpace(name: gaugeCoordinateSpace)
				.frame(width: geometry.diameter, height: geometry.diameter, alignment: .center)
			}
			.aspectRatio(1.0, contentMode: .fit)
			.background(Color.clear)
		}
	}
}

#Preview {
	Standard.GeometryView() { geom in
		Text("Hello")
			.foregroundColor(Color.blue)
	}
}
