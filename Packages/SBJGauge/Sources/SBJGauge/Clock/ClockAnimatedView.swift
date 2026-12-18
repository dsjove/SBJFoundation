//
//  ClockAnimatedView.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/16/25.
//

import SwiftUI

public extension Clock {
	@MainActor
	struct AnimatedView: View {
		public init() {}

		public var body: some View {
			TimelineView(.periodic(from: .now, by: 0.5)) { context in
				ClockView(.init(clock: context.date))
			}
		}
	}
}

#Preview {
	Clock.AnimatedView()
}
