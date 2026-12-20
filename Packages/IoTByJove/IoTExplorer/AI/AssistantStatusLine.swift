import SwiftUI

@MainActor
struct AssistantStatusLine: View {
	let host: SystemHost

	var body: some View {
		Text(verbatim: host.status)
			.font(.callout)
			.foregroundStyle(.secondary)
			.lineLimit(2)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(.horizontal, 8)
			.frame(height: 44)
			.fixedSize(horizontal: false, vertical: true)
			.accessibilityHidden(host.status.isEmpty)
	}
}
