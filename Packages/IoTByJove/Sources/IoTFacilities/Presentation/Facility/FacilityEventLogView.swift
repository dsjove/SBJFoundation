import Foundation
import SwiftUI

/// Scroll back through chronological events; new events remain available at the end.
@MainActor
public struct FacilityEventLogView: View {
	private let log: FacilityEventLog

	public init(log: FacilityEventLog) { self.log = log }

	public var body: some View {
		ScrollViewReader { proxy in
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 5) {
					ForEach(log.entries) { event in
						VStack(alignment: .leading, spacing: 2) {
							Text(event.timestamp.formatted(date: .omitted, time: .standard))
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
							Text(verbatim: event.message)
								.font(.callout)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.id(event.id)
					}
				}
				.padding(8)
			}
			.defaultScrollAnchor(.bottom)
			.onAppear {
				if let id = log.entries.last?.id { proxy.scrollTo(id, anchor: .bottom) }
			}
		}
		.frame(minHeight: 70, idealHeight: 140, maxHeight: 240)
	}
}
