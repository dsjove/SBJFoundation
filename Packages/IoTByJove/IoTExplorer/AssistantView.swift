import SwiftUI
#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
import SBJStructuredAI
import IoTAI
#endif

/// One app-facing assistant surface. AI capability and availability are internal details.
@MainActor
struct AssistantView: View {
	private let host: ExplorerController

	init(host: ExplorerController) { self.host = host }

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

@MainActor
private struct AssistantStatusLine: View {
	private let host: ExplorerController

	init(host: ExplorerController) { self.host = host }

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

#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)

@MainActor
private struct AssistantAIView: View {
	private let host: ExplorerController
	@AppStorage("Explorer.Layout.assistantTranscriptHeight") private var transcriptHeight = 140.0
	private let session = SBJAssistantSession<IoTAssistantStatus>(
		options: .init(
			hasSpeechToggle: true,
			hasMicrophoneToggle: true,
			hasDiagnostics: true,
			hasShareDialog: true,
			hasFeedbackDialog: true,
			simpleCommands: true,
			hasResetButton: true,
			allowsTextInput: true,
			hasSearch: false
		)
	)

	init(host: ExplorerController) { self.host = host }

	var body: some View {
		IoTAssistantView(
			isActive: host.isActive,
			transcriptHeight: $transcriptHeight,
			session: session,
			attachStatusReceiver: { host.attachStatusReceiver($0) },
			acquire: {
				IoTAssistantHost(
					snapshot: { [host] in host.assistantSnapshot() },
					perform: { [host] in host.performAssistantAction($0, matching: $1) }
				).makeAssistant()
			},
			fallback: { AssistantStatusLine(host: host) }
		)
	}
}
#endif
