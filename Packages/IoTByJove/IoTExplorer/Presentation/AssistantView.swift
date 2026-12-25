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
	@AppStorage("Explorer.Layout.assistantPanelHeight") private var panelHeight = 240.0
	#if !os(macOS)
	@GestureState private var resizeTranslation: CGFloat = 0
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	#endif
	@State private var session = SBJAssistantSession<ExplorerConfiguration>(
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
		#if os(macOS)
		assistant
			.frame(minHeight: 100, idealHeight: max(100, CGFloat(panelHeight)), maxHeight: .infinity)
			.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
				guard height.isFinite, height >= 100, abs(Double(height) - panelHeight) >= 1 else { return }
				panelHeight = Double(height)
			}
		#else
		VStack(spacing: 0) {
			resizeHandle
			assistant
		}
		.frame(height: clampedHeight(CGFloat(panelHeight) - resizeTranslation))
		#endif
	}

	private var assistant: some View {
		IoTAssistantView(
			host: host,
			session: session,
			configuration: .init(
				domainInstructions: "You assist the user with the installed IoT equipment. Requested power is not measured feedback. RFID sightings do not establish connectivity. Set the Connected property to true or false to request connection or disconnection. Read connection state before operating outputs. A successful write is not physical confirmation.",
				toolScope: .full
			)
		)
	}

	#if !os(macOS)
	private func clampedHeight(_ height: CGFloat) -> CGFloat {
		min(max(height, 120), verticalSizeClass == .compact ? 240 : 420)
	}

	private var resizeHandle: some View {
		Image(systemName: "line.3.horizontal")
			.font(.caption)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, minHeight: 28)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0, coordinateSpace: .global)
					.updating($resizeTranslation) { value, translation, _ in
						translation = value.translation.height
					}
					.onEnded { value in
						panelHeight = Double(clampedHeight(CGFloat(panelHeight) - value.translation.height))
					}
			)
			.accessibilityLabel("Assistant height")
			.accessibilityAdjustableAction { direction in
				switch direction {
				case .increment:
					panelHeight = Double(clampedHeight(CGFloat(panelHeight) + 24))
				case .decrement:
					panelHeight = Double(clampedHeight(CGFloat(panelHeight) - 24))
				@unknown default: break
				}
			}
	}
	#endif
}

#endif
