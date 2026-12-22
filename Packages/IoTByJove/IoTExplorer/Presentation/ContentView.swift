import IoTFacilities
import SwiftUI
import IoTByJove

@MainActor
struct ContentView: View {
	@State private var host = ExplorerController(
		configuration: ExplorerConfiguration(),
		navigationOwnsConnection: ContentView.navigationOwnsConnection,
		rebuild: ExplorerConfiguration.init
	)
	@AppStorage("Explorer.Layout.discoveryVisible") private var discoveryVisible = true
	@AppStorage("Explorer.Layout.discoveryWidth") private var discoveryWidth = 230.0
	@AppStorage("Explorer.Layout.reportVisible") private var reportVisible = false

	private static var navigationOwnsConnection: Bool {
		#if os(watchOS)
		true
		#else
		false
		#endif
	}

	private var navigation: some View {
		BLEFacilityNavigationView(
			host: host,
			locations: host.configuration.locations,
			discoveryVisible: $discoveryVisible,
			discoveryWidth: $discoveryWidth,
			reportVisible: $reportVisible,
			saveReportedName: { host.configuration.storage.saveReportedName($0, device: $1) }
		)
	}
	@Environment(\.scenePhase) private var phase

	var body: some View {
		layout
			.onAppear { host.appear(active: phase == .active) }
			.onChange(of: phase) { _, newPhase in
				host.phaseChanged(active: newPhase == .active, background: newPhase == .background)
			}
			.onDisappear { host.disappear() }
	}

	@ViewBuilder
	private var layout: some View {
		#if os(macOS)
		// Let the window propose its content-area size below the native toolbar.
		// Clipping the NavigationSplitView itself interferes with its safe area.
		GeometryReader { geometry in
			VSplitView {
				navigation
					.frame(minHeight: 180, maxHeight: .infinity)
				AssistantView(host: host)
					.clipped()
					.zIndex(1)
			}
			.frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
		}
		#else
		VStack(spacing: 0) {
			navigation
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			AssistantView(host: host)
				.fixedSize(horizontal: false, vertical: true)
				.layoutPriority(1)
		}
		#endif
	}
}
