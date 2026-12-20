import SwiftUI

/// One app-facing assistant surface. AI capability and availability are internal details.
@MainActor
struct AssistantView: View {
	let host: SystemHost

	var body: some View {
		VStack(spacing: 0) {
			Divider()
			#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
			AssistantAIView(host: host)
			#else
			AssistantStatusLine(host: host)
			#endif
		}
		.frame(maxWidth: .infinity)
		.background(.regularMaterial)
		.clipped()
	}
}
