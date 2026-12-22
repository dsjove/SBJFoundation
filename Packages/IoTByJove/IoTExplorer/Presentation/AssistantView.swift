import SwiftUI
import IoTFacilities
#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
import SBJStructuredAI
import IoTAI
import IoTByJove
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
			FacilityEventLogView(log: host.log)
			#endif
		}
		.frame(maxWidth: .infinity)
		.background(.regularMaterial)
		.clipped()
	}
}

#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)

@MainActor
private struct AssistantAIView: View {
	private let host: ExplorerController
	@AppStorage("Explorer.Layout.assistantTranscriptHeight") private var transcriptHeight = 140.0
	private let session = SBJAssistantSession<ExplorerConfiguration>(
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
			host: host,
			transcriptHeight: $transcriptHeight,
			session: session,
			configuration: .init(
				domainInstructions: "You assist the user with the installed IoT equipment. Requested power is not measured feedback. RFID sightings do not establish connectivity.",
				toolScope: .readOnly
			)
		)
	}
}

#endif
