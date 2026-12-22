import Foundation
import SwiftUI
import IoTByJove

/// Native navigation owns presentation; BLEFacilityHost owns retained device connections.
@MainActor
public struct BLEFacilityNavigationView<Configuration: BLEFacilityConfiguration>: View {
	private let host: BLEFacilityHost<Configuration>
	private let locations: RFIDLocations?
	private let saveReportedName: (String?, UUID) -> Void
	@Binding private var discoveryVisible: Bool
	@Binding private var discoveryWidth: Double
	@Binding private var reportVisible: Bool

	public init(
		host: BLEFacilityHost<Configuration>,
		locations: RFIDLocations?,
		discoveryVisible: Binding<Bool>,
		discoveryWidth: Binding<Double>,
		reportVisible: Binding<Bool>,
		saveReportedName: @escaping (String?, UUID) -> Void
	) {
		self.host = host
		self.locations = locations
		_discoveryVisible = discoveryVisible
		_discoveryWidth = discoveryWidth
		_reportVisible = reportVisible
		self.saveReportedName = saveReportedName
	}
	#if !os(watchOS)
	@State private var columns: NavigationSplitViewVisibility = .all
	@State private var compactColumn: NavigationSplitViewColumn = .sidebar
	#endif
	@State private var compactReportVisible = false
	#if os(iOS) || os(visionOS)
	@Environment(\.horizontalSizeClass) private var sizeClass
	#endif

	@ViewBuilder
	public var body: some View {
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
		FacilityBrowser(
			client: host.configuration.client,
			repository: host.configuration.repository,
			selection: selection,
			busy: host.selectionBlocked,
			locations: locations,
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

	private func deviceControls(entry: FacilityEntry, active: FacilityHostSession) -> FacilityControlView {
		FacilityControlView(
			context: host.viewContext(for: active),
			closing: host.closing,
			saveReportedName: { saveReportedName($0, entry.id.device) }
		)
	}

	private func toggleReport() {
		reportPresentation.wrappedValue.toggle()
	}

	@ViewBuilder
	private var report: some View {
		if host.route != nil, let active = host.session {
			FacilityReportView(
				system: host.configuration.system,
				context: host.viewContext(for: active),
				closing: host.closing
			)
			.id(ObjectIdentifier(active))
		} else {
			Text("Device report").foregroundStyle(.secondary)
		}
	}
}
