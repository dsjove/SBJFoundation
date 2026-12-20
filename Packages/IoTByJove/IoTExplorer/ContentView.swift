import IoTFacilities
import SwiftUI
import IoTByJove
import IoTVendors

@MainActor
struct ContentView: View {
	@State private var host = SystemHost(catalog: SampleCatalog())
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
				ExplorerNavigationView(host: host)
					.frame(minHeight: 180, maxHeight: .infinity)
				AssistantView(host: host)
					.clipped()
					.zIndex(1)
			}
			.frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
		}
		#else
		VStack(spacing: 0) {
			ExplorerNavigationView(host: host)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			AssistantView(host: host)
				.fixedSize(horizontal: false, vertical: true)
				.layoutPriority(1)
		}
		#endif
	}
}

/// Native navigation owns presentation; SystemHost owns retained device connections.
@MainActor
private struct ExplorerNavigationView: View {
	let host: SystemHost
	#if !os(watchOS)
	@AppStorage("Explorer.Layout.discoveryVisible") private var discoveryVisible = true
	@AppStorage("Explorer.Layout.discoveryWidth") private var discoveryWidth = 230.0
	@AppStorage("Explorer.Layout.reportVisible") private var reportVisible = false
	@State private var columns: NavigationSplitViewVisibility = .all
	@State private var compactColumn: NavigationSplitViewColumn = .sidebar
	#endif
	@State private var compactReportVisible = false
	#if os(iOS) || os(visionOS)
	@Environment(\.horizontalSizeClass) private var sizeClass
	#endif

	@ViewBuilder
	var body: some View {
		#if os(watchOS)
		watchNavigation
			.onChange(of: host.route) { _, route in
				if route == nil { compactReportVisible = false }
			}
		#else
		presentation
			.onAppear { columns = discoveryVisible ? .all : .detailOnly }
			.onChange(of: columns) { _, value in
				guard !usesCompactReport, value != .automatic else { return }
				discoveryVisible = value != .detailOnly
			}
			.onChange(of: host.route) { _, route in
				compactColumn = route == nil ? .sidebar : .detail
				if route == nil { compactReportVisible = false }
			}
			.onChange(of: compactColumn) { _, column in
				// Returning to discovery changes selection, not connection ownership.
				if usesCompactReport && column == .sidebar && host.route != nil { host.select(nil) }
			}
		#endif
	}

	private var usesCompactReport: Bool {
		#if os(macOS)
		false
		#elseif os(watchOS) || os(tvOS)
		true
		#else
		sizeClass == .compact
		#endif
	}

	private var reportPresentation: Binding<Bool> {
		#if os(watchOS)
		$compactReportVisible
		#else
		usesCompactReport ? $compactReportVisible : $reportVisible
		#endif
	}

	#if os(watchOS)
	/// A single navigation destination defines the lifetime of the Watch connection.
	private var watchNavigation: some View {
		NavigationStack(path: Binding<[FacilityEntry.ID]>(
			get: { host.route.map { [$0] } ?? [] },
			set: { host.select($0.last) }
		)) {
			browser
				.navigationTitle("Devices")
				.navigationDestination(for: FacilityEntry.ID.self) { _ in controlPane }
		}
		.sheet(isPresented: $compactReportVisible) {
			VStack(spacing: 4) {
				report
				Button("Done") { compactReportVisible = false }
			}
		}
	}
	#else
	@ViewBuilder
	private var presentation: some View {
		#if os(macOS) || os(iOS) || os(visionOS)
		splitView
			.inspector(isPresented: reportPresentation) {
				report
					.inspectorColumnWidth(min: 240, ideal: 340, max: 700)
			}
		#else
		splitView
			.sheet(isPresented: $compactReportVisible) {
				VStack(spacing: 4) {
					report
					Button("Done") { compactReportVisible = false }
				}
			}
		#endif
	}

	private var splitView: some View {
		NavigationSplitView(
			columnVisibility: $columns,
			preferredCompactColumn: $compactColumn,
			sidebar: { sidebar },
			detail: { controlPane }
		)
		.navigationSplitViewStyle(.balanced)
	}

	private var sidebar: some View {
		browser
			.navigationTitle("Devices")
			.navigationSplitViewColumnWidth(min: 180, ideal: CGFloat(discoveryWidth), max: 380)
			.onGeometryChange(for: CGFloat.self) { proxy in
				proxy.size.width
			} action: { width in
				guard !usesCompactReport, columns != .detailOnly, (180...380).contains(width) else { return }
				if abs(discoveryWidth - Double(width)) >= 1 { discoveryWidth = Double(width) }
			}
	}
	#endif

	private var selection: Binding<FacilityEntry.ID?> {
		Binding(get: { host.route }, set: { host.select($0) })
	}

	private var browser: some View {
		DeviceBrowser(
			client: host.catalog.client,
			repository: host.catalog.repository,
			selection: selection,
			busy: host.selectionBlocked,
			locations: host.catalog.locations,
			setScanning: host.setScanning,
			reset: host.resetScanner,
			resetting: host.resettingScanner
		)
	}

	private var controlPane: some View {
		controls
			.toolbar {
				ToolbarItem {
					Button(action: toggleReport) {
						Label("Device Report", systemImage: "list.bullet.rectangle")
					}
					.accessibilityLabel(reportPresentation.wrappedValue ? "Hide Device Report" : "Show Device Report")
				}
			}
	}

	@ViewBuilder
	private var controls: some View {
		if host.route != nil, let entry = host.selected, let active = host.session {
			deviceControls(entry: entry, active: active)
				.id(ObjectIdentifier(active))
		} else {
			Text("Select a device").foregroundStyle(.secondary)
		}
	}

	private func deviceControls(entry: FacilityEntry, active: DeviceSelection) -> DeviceControlView {
		DeviceControlView(
			catalog: host.catalog,
			entry: entry,
			device: active.device,
			closing: host.closing,
			disconnect: { host.disconnect(active) },
			controls: { powerPanel(entry: entry, active: active) }
		)
	}

	private func toggleReport() {
		reportPresentation.wrappedValue.toggle()
	}

	private func powerPanel(entry: FacilityEntry, active: DeviceSelection) -> PowerPanel<BLEUARTOutcome>? {
		guard let cube = active.cube else { return nil }
		return PowerPanel<BLEUARTOutcome>(
			disconnect: { host.disconnect(active) },
			outputs: cube.outputs,
			control: { output in
				Binding<Double>(
					get: { output.control },
					set: { host.request($0, output: output, active: active) }
				)
			},
			battery: cube.battery,
			icon: entry.value.icon,
			connectionState: active.device.connectionState,
			allOff: { host.zeroOutputs(active) }
		)
	}

	@ViewBuilder
	private var report: some View {
		if host.route != nil, let entry = host.selected, let active = host.session {
			DeviceReportView(
				catalog: host.catalog,
				entry: entry,
				device: active.device,
				closing: host.closing,
				monitor: host.navigationOwnsConnection ? nil : { host.keepListening(active) }
			)
			.id(ObjectIdentifier(active))
		} else {
			Text("Device report").foregroundStyle(.secondary)
		}
	}
}
