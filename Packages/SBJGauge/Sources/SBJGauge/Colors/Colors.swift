//
//  ColorsView.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/20/25.
//

import SwiftUI

public enum Colors {
	@MainActor
	public struct ColorsView: View {
		public init() { }

		public var body: some View {
			TimelineView(.periodic(from: .now, by: 1.0)) { context in
				let model = {
					var m = Model()
					m.value = abs(Int(context.date.timeIntervalSinceReferenceDate)) % Colors.palette.count
					return m
				}()
				Standard.GeometryView() { geom in
					Power.BackgroundView(geom: geom, color: Colors.palette[model.value])
					Standard.RadialTickView(geom, model, model.ticks[0], radius: 0.88) { notch in
						Circle()
							.fill(Colors.palette[notch.idx])
							.frame(width: geom.width(0.1))
							.overlay(Text(notch.idx.description).font(.caption).foregroundColor(Color.white))
						if notch.idx == model.value {
							Circle()
								.stroke(Colors.palette[notch.idx] == .black ? Color.white : Color.black, lineWidth: geom.width(0.01))
								.frame(width: geom.width(0.1))
						}
					}
				}
			}
		}
	}

	struct Model: RadialModel {
		var values: [Int] = [0]
		var range: ClosedRange<Int> = 0...Colors.palette.count
		var clampStyle: ClampStyle = .cycleOpenUpper
		var angles: ClosedRange<Angle> = .degrees(0) ... .degrees(360)
		var ticks: [TickSequence<Int>] = [.init(1, ends: .cycleOpenUpper)]
	}
}

extension Colors {
	public static let palette: [Color] = [
		.red, .orange, .yellow, .green, .mint, .teal, .cyan, .blue,
		.indigo, .purple, .pink, .brown, .white, .gray, .black,
	]
}

#Preview {
	Colors.ColorsView()
}
