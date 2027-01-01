import SwiftUI
import IoTByJove
import SBJLocalization

@MainActor
public struct FacilityControlView: View {
	private let context: FacilityViewContext
	private let closing: Bool
	private let showsInlineDisconnect: Bool
	private let canEditReportedName: Bool
	private let saveReportedName: (String?) -> Void
	private var entry: FacilityEntry { context.entry }
	private var disconnect: () -> Void { context.disconnect }

	public init(
		context: FacilityViewContext,
		closing: Bool,
		saveReportedName: @escaping (String?) -> Void,
		showsInlineDisconnect: Bool = true,
		canEditReportedName: Bool = true
	) {
		self.context = context
		self.closing = closing
		self.showsInlineDisconnect = showsInlineDisconnect
		self.canEditReportedName = canEditReportedName
		self.saveReportedName = saveReportedName
	}

	@State private var editingName = false

	public var body: some View {
		VStack(spacing: 0) {
			if entry.connectionState == .connected {
				ScrollView { controlPane.padding(6) }
			} else {
				ProgressView(entry.connectionState.presentedValue)
				Button(IoTNomenclature.iotCancelConnection.title, action: disconnect)
					.accessibility(IoTNomenclature.iotCancelConnection)
			}
		}
		#if !os(watchOS) && !os(tvOS)
		.buttonStyle(.bordered)
		#endif
		.disabled(closing)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: entry.connectionState == .connected ? .top : .center)
		#if os(watchOS)
		.navigationTitle(entry.name)
		.toolbar {
			ToolbarItem { nameEditButton }
		}
		#else
		.navigationTitle("")
		.toolbar {
			ToolbarItem(placement: namePlacement) {
				nameEditButton
			}
			#if os(macOS) || os(iOS) || os(visionOS)
			if #available(macOS 26.0, iOS 26.0, visionOS 26.0, *) {
				nameTitleItem.sharedBackgroundVisibility(.hidden)
			} else {
				nameTitleItem
			}
			#else
			nameTitleItem
			#endif
		}
		#endif
		.sheet(isPresented: $editingName) {
			VStack {
				FacilityNameEditor(facility: entry.facility, managesReportedName: entry.usesRegistry, registeredName: entry.reportedName, canEditReportedName: canEditReportedName) { name in
					saveReportedName(name)
				}
				Button("Done") { editingName = false }
			}
			.padding(6)
		}
	}

	private var nameEditButton: some View {
		Button { editingName = true } label: {
			Label("Edit names", systemImage: "pencil")
				.labelStyle(.iconOnly)
		}
		.disabled(closing)
		#if os(macOS)
		.help("Edit names")
		#endif
	}

	#if !os(watchOS)
	private var nameTitleItem: some ToolbarContent {
		ToolbarItem(placement: namePlacement) {
			Text(entry.name)
				.font(.headline)
				.lineLimit(1)
		}
	}

	private var namePlacement: ToolbarItemPlacement {
		#if os(iOS)
		.topBarLeading
		#else
		.navigation
		#endif
	}
	#endif

	private var controlPane: some View {
		VStack(spacing: 6) {
			if showsInlineDisconnect {
				Button(IoTNomenclature.iotDisconnect.title, action: disconnect)
					.accessibility(IoTNomenclature.iotDisconnect)
			}
			if let presentation = entry.presentation {
				presentation.controls(context)
			} else {
				FacilityRegistryIcon(record: entry.registration, fallback: entry.facility.icon).frame(width: 96, height: 64)
				Text("No configured controls").foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity)
	}
}
