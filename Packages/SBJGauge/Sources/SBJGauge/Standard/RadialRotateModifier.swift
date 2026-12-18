//
//  RadialRotateModifier.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/1/25.
//

import SwiftUI

extension Standard {
	@MainActor
	public struct RadialRotateModifier<Value>: ViewModifier {
		let needle: Needle<Value>
		let clockwise: Bool

		public init(needle: Needle<Value>, clockwise: Bool = true) {
			self.needle = needle
			self.clockwise = clockwise
		}

		public func body(content: Content) -> some View {
			let rotation = needle.angle * (clockwise ? 1 : -1)

			content
				.rotationEffect(rotation)
		}
	}
}

public extension View {
	func radialRotate<Value>(_ needle: Needle<Value>, clockwise: Bool = true) -> some View {
		return self.modifier(Standard.RadialRotateModifier(needle: needle, clockwise: clockwise))
	}
}

#Preview {
	Standard.GeometryView() { geom in
		Standard.NeedleView(geom: geom)
			.radialRotate(StandardModel(standard: 3.33).needle())
	}
}
