import IoTFacilities
import SwiftUI
import IoTByJove
#if !os(watchOS) && !os(tvOS)
import SBJStructuredEditor
import SBJStructure
#endif

@MainActor
struct ContentView: View {
	private let storage = ExplorerStorage.shared

	var body: some View {
		Group {
			if storage.loaded {
				ExplorerWorkspace(storage: storage)
			} else if let error = storage.error {
				VStack(spacing: 12) {
					Text("Installation could not be opened").font(.headline)
					Text(error).font(.caption)
					Button("Retry") { Task { await storage.load() } }
				}.padding()
			} else {
				ProgressView("Opening installation…")
			}
		}
		.task { await storage.load() }
	}
}

@MainActor
private struct ExplorerWorkspace: View {
	private let storage: ExplorerStorage
	@State private var host: ExplorerController
	@State private var editingRegistry = false

	init(storage: ExplorerStorage) {
		self.storage = storage
		_host = State(initialValue: ExplorerController(
			configuration: ExplorerConfiguration(storage: storage),
			navigationOwnsConnection: Self.navigationOwnsConnection,
			rebuild: { ExplorerConfiguration(storage: storage) }
		))
	}
	@AppStorage("Explorer.Layout.discoveryVisible") private var discoveryVisible = true
	@AppStorage("Explorer.Layout.discoveryWidth") private var discoveryWidth = 230.0
	@AppStorage("Explorer.Layout.reportVisible") private var reportVisible = false
	@State private var editingStructure = false

	private var editStructure: (@MainActor () -> Void)? {
		#if !os(watchOS) && !os(tvOS)
		return { editingStructure = true }
		#else
		return nil
		#endif
	}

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
			discoveryVisible: $discoveryVisible,
			discoveryWidth: $discoveryWidth,
			reportVisible: $reportVisible,
			saveReportedName: { _, _ in },
			editStructure: editStructure,
			editRegistry: { editingRegistry = true },
			saveFacilityName: { storage.saveReportedName($0, entry: $1) },
			canEditReportedName: storage.canEdit
		)
	}
	@Environment(\.scenePhase) private var phase

	var body: some View {
		VStack(spacing: 0) {
			if let error = storage.error {
				HStack {
					Text("Registry: \(error)").font(.caption)
					Button("Retry save") { storage.save() }
				}.padding(6)
			}
			#if os(watchOS)
			Text("Registry is read-only on Apple Watch").font(.caption)
			#endif
			layout
		}
			.sheet(isPresented: $editingRegistry) {
				FacilityRegistryView(registry: storage.registry, repository: host.configuration.repository,
					canEdit: storage.canEdit)
			}
			.onAppear { host.appear(active: phase == .active) }
			.onChange(of: phase) { _, newPhase in
				host.phaseChanged(active: newPhase == .active, background: newPhase == .background)
			}
			.onDisappear { host.disappear() }
			#if !os(watchOS) && !os(tvOS)
			.sheet(isPresented: $editingStructure) {
				ExplorerStructureEditor(host: host)
			}
			#endif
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

#if !os(watchOS) && !os(tvOS)
/// Inspect and edit the actual installation, not a snapshot of the report.
@MainActor
private struct ExplorerStructureEditor: View {
	private let host: ExplorerController
	@State private var document: FacilityDocument<ExplorerConfiguration>
	@Environment(\.dismiss) private var dismiss

	init(host: ExplorerController) {
		self.host = host
		_document = State(initialValue: host.liveDocument())
	}

	var body: some View {
		let root = host.configuration
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("Live object graph").font(.headline)
				Spacer()
				Button("Done") { dismiss() }
			}
			SBJEditorCore(
				liveValue: root,
				revision: {
					guard let current = document.read(), current.content === root else { return nil }
					return current.version
				}
			)
			.id(ObjectIdentifier(root))
		}
		.padding(12)
		#if os(macOS)
		.frame(minWidth: 480, idealWidth: 680, minHeight: 400, idealHeight: 600)
		#endif
	}
}
#endif
