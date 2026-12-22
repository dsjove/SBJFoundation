#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
import Foundation
import SwiftUI
import SBJLocalization
import SBJStructure
import IoTFacilities
import SBJStructuredAI

/// Reusable assistant presentation. The application supplies its lifecycle,
/// status fallback, preferences and session configuration.
@available(iOS 26.0, macOS 26.0, macCatalyst 26.0, visionOS 26.0, *)
@MainActor
public struct IoTAssistantView<Root, Fallback: View>: View {
	private let isActive: Bool
	@Binding private var transcriptHeight: Double
	private let attachStatusReceiver: @MainActor ((@MainActor (String) -> Void)?) -> Void
	private let acquire: @MainActor () async throws -> SBJAssistant<Root>?
	private let fallback: @MainActor () -> Fallback
	private let minimumTranscriptHeight: CGFloat = 24
	#if !os(macOS)
	@GestureState private var resizeTranslation: CGFloat = 0
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	#endif

	@State private var session: SBJAssistantSession<Root>

	public init(
		isActive: Bool,
		transcriptHeight: Binding<Double>,
		session: SBJAssistantSession<Root>,
		attachStatusReceiver: @escaping @MainActor ((@MainActor (String) -> Void)?) -> Void,
		acquire: @escaping @MainActor () async throws -> SBJAssistant<Root>?,
		@ViewBuilder fallback: @escaping @MainActor () -> Fallback
	) {
		self.isActive = isActive
		_transcriptHeight = transcriptHeight
		_session = State(initialValue: session)
		self.attachStatusReceiver = attachStatusReceiver
		self.acquire = acquire
		self.fallback = fallback
	}

	public var body: some View {
		Group {
			if isActive, let manager = session.viewModel {
				Group {
					if manager.availability == .ready && !manager.preparationFailed {
						conversation(manager)
					} else {
						fallback()
					}
				}
				.sbjAssistantLifecycle(viewModel: manager)
			} else {
				fallback()
			}
		}
		.onChange(of: session.viewModel.map { ObjectIdentifier($0) }, initial: true) { _, _ in
			guard let assistant = session.viewModel?.assistant else {
				attachStatusReceiver(nil)
				return
			}
			attachStatusReceiver { [weak assistant] text in
				assistant?.appendStatus(text)
			}
		}
		.task(id: isActive) {
			if isActive {
				session.acquire(acquire)
			} else {
				session.stop()
			}
		}
	}

	private func conversation(_ manager: SBJAssistantViewModel<Root>) -> some View {
		VStack(alignment: .leading, spacing: 0) {
			#if !os(macOS)
			resizeHandle
			#endif
			if manager.pendingReview != nil {
				#if os(macOS)
				// A review must be able to shrink with the native split pane, too.
				ScrollView {
					review(manager)
				}
				.frame(minHeight: 0, idealHeight: 120, maxHeight: 180)
				.clipped()
				#else
				review(manager)
				#endif
			}
			transcript(manager)
			SBJAssistantAvailabilityView(viewModel: manager)
				.fixedSize(horizontal: false, vertical: true)
				.layoutPriority(1)
			SBJAssistantComposer(viewModel: manager, verticalPadding: 4)
				.fixedSize(horizontal: false, vertical: true)
				.layoutPriority(1)
		}
		.frame(maxWidth: 820)
		#if os(macOS)
		// Accept the pane's offered height; never size against the full window.
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.clipped()
		#endif
	}

	private func review(_ manager: SBJAssistantViewModel<Root>) -> some View {
		SBJAssistantMutationReviewView(viewModel: manager)
	}

	/// Only the AI transcript is resizable; the composer remains at the bottom.
	@ViewBuilder
	private func transcript(_ manager: SBJAssistantViewModel<Root>) -> some View {
		#if os(macOS)
		SBJAssistantTranscriptView(viewModel: manager)
			.frame(
				minHeight: minimumTranscriptHeight,
				idealHeight: max(minimumTranscriptHeight, CGFloat(transcriptHeight)),
				maxHeight: .infinity
			)
			.clipped()
			.onGeometryChange(for: CGFloat.self) { proxy in
				proxy.size.height
			} action: { height in
				guard manager.pendingReview == nil, height >= minimumTranscriptHeight, height.isFinite else { return }
				if abs(Double(height) - transcriptHeight) >= 1 {
					transcriptHeight = Double(height)
				}
			}
		#else
		SBJAssistantTranscriptView(viewModel: manager)
			.frame(height: clampedTranscriptHeight(CGFloat(transcriptHeight) - resizeTranslation))
			.clipped()
		#endif
	}

	#if !os(macOS)
	private func clampedTranscriptHeight(_ height: CGFloat) -> CGFloat {
		CGFloat(Double(height).clamped(to: Double(minimumTranscriptHeight)...(verticalSizeClass == .compact ? 140 : 320)))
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
						transcriptHeight = Double(clampedTranscriptHeight(
							CGFloat(transcriptHeight) - value.translation.height
						))
					}
			)
			.accessibilityLabel("Assistant height")
			.accessibilityAdjustableAction { direction in
				switch direction {
				case .increment:
					transcriptHeight = Double(clampedTranscriptHeight(CGFloat(transcriptHeight) + 24))
				case .decrement:
					transcriptHeight = Double(clampedTranscriptHeight(CGFloat(transcriptHeight) - 24))
				@unknown default: break
				}
			}
	}
	#endif

}
@available(iOS 26.0, macOS 26.0, macCatalyst 26.0, visionOS 26.0, *)
public extension IoTAssistantView where Root: BLEFacilityConfiguration & SBJStructured, Fallback == FacilityEventLogView {
	init(
		host: BLEFacilityHost<Root>,
		transcriptHeight: Binding<Double>,
		session: SBJAssistantSession<Root>,
		configuration: SBJAIConfiguration
	) {
		self.init(
			isActive: host.isActive,
			transcriptHeight: transcriptHeight,
			session: session,
			attachStatusReceiver: { host.attachStatusReceiver($0) },
			acquire: { SBJAssistant(host: host.informationSource(), configuration: configuration) },
			fallback: { FacilityEventLogView(log: host.log) }
		)
	}
}
#endif
