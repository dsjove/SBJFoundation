import IoTFacilities
import SwiftUI
import IoTByJove
import IoTVendors
import SBJLocalization

@MainActor
struct DeviceControlView: View {
	let catalog: SampleCatalog
	let entry: FacilityEntry
	let device: BLEDevice
	let closing: Bool
	let disconnect: () -> Void
	let controls: () -> PowerPanel<BLEUARTOutcome>?

	@State private var editingName = false

	var body: some View {
		VStack(spacing: 0) {
			if device.connectionState == .connected {
				ScrollView { controlPane(controls()).padding(6) }
			} else {
				ProgressView(device.connectionState.presentedValue)
				Button(IoTNomenclature.iotCancelConnection.title, action: disconnect)
					.accessibility(IoTNomenclature.iotCancelConnection)
			}
		}
		#if !os(watchOS) && !os(tvOS)
		.buttonStyle(.bordered)
		#endif
		.disabled(closing)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
			ToolbarItem(placement: namePlacement) {
				Text(entry.name)
					.font(.headline)
					.lineLimit(1)
			}
			#if os(macOS) || os(iOS) || os(visionOS)
			.sharedBackgroundVisibility(.hidden)
			#endif
		}
		#endif
		.sheet(isPresented: $editingName) {
			VStack {
				FacilityNameEditor(facility: entry.value) { name in
					catalog.saveReportedName(name, device: device.id)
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
	private var namePlacement: ToolbarItemPlacement {
		#if os(iOS)
		.topBarLeading
		#else
		.navigation
		#endif
	}
	#endif

	@ViewBuilder
	private func controlPane(_ panel: PowerPanel<BLEUARTOutcome>?) -> some View {
		VStack(spacing: 6) {
			panel
			if let direct = entry.value as? JoveBLEFacility {
				DirectPanel(facility: direct, disconnect: disconnect).id(direct.sessionID)
			}
			if case nil = panel, !(entry.value is JoveBLEFacility) {
				HStack {
					Button(action: disconnect) { Image(symbol: device.connectionState.symbol) }
						.accessibility(IoTNomenclature.iotDisconnect)
					Spacer()
				}
			}
			if let reader = entry.value as? RFIDStation {
				if let display = reader.display {
					MatrixPanel(display: display, canWrite: canWriteMatrix(display))
						.id(ObjectIdentifier(display))
				}
			}
			if case nil = panel, !(entry.value is JoveBLEFacility), !(entry.value is RFIDStation) {
				entry.value.icon.image.resizable().scaledToFit().frame(width: 96)
				Text("No configured controls").foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity)
	}

	private func canWriteMatrix(_ display: ArduinoDisplay) -> Bool {
		guard device.connectionState == .connected, let address = display.frame.controlAddress else { return false }
		let identity = device.service.characteristic(for: address)
		return device.discoveredCharacteristics.contains {
			$0.identity == identity && !$0.ambiguous &&
				($0.capabilities.contains(.write) || $0.capabilities.contains(.writeWithoutResponse))
		}
	}

}
