#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
import SwiftUI
import SBJStructure
import IoTFacilities
import SBJStructuredAI

/// Connect the standard assistant presentation to a live equipment host.
@available(iOS 26.0, macOS 26.0, macCatalyst 26.0, visionOS 26.0, *)
@MainActor
public struct IoTAssistantView<Root: BLEFacilityConfiguration & SBJStructured>: View {
	private let host: BLEFacilityHost<Root>
	private let session: SBJAssistantSession<Root>
	private let configuration: SBJAIConfiguration

	public init(
		host: BLEFacilityHost<Root>,
		session: SBJAssistantSession<Root>,
		configuration: SBJAIConfiguration
	) {
		self.host = host
		self.session = session
		self.configuration = configuration
	}

	public var body: some View {
		Group {
			if host.isActive, let manager = session.viewModel {
				let isReady = manager.availability == .ready && !manager.preparationFailed
				ZStack {
					// Keep the shared availability monitor alive while showing the log.
					SBJAssistantView(viewModel: manager)
						.opacity(isReady ? 1 : 0)
						.allowsHitTesting(isReady)
						.accessibilityHidden(!isReady)
					if !isReady {
						FacilityEventLogView(log: host.log)
					}
				}
			} else {
				FacilityEventLogView(log: host.log)
			}
		}
		.onChange(of: session.viewModel.map { ObjectIdentifier($0) }, initial: true) { _, _ in
			guard let assistant = session.viewModel?.assistant else {
				host.attachStatusReceiver(nil)
				return
			}
			host.attachStatusReceiver { [weak assistant] text in assistant?.appendStatus(text) }
		}
		.task(id: host.isActive) {
			if host.isActive {
				session.acquire {
					SBJAssistant(host: host.informationSource(), configuration: configuration)
				}
			} else {
				session.stop()
			}
		}
	}
}
#endif
