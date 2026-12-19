import SwiftUI

/// One app-facing assistant surface. AI capability and availability are internal details.
@MainActor
struct SystemAssistantBar: View {
	let host: SystemHost

	var body: some View {
		VStack(spacing: 0) {
			Divider()
			#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
			SystemAIBar(host: host)
			#else
			ExplorerStatusLine(host: host)
			#endif
		}
		.frame(maxWidth: .infinity)
		.background(.regularMaterial)
	}
}

@MainActor
struct ExplorerStatusLine: View {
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
