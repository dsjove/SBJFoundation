import Foundation
import SwiftUI
import IoTByJove
import SBJLocalization

/// Browser for logical facilities with BLE radio and scan status.
@MainActor
public struct FacilityBrowser: View {
	private let client: BLEClient
	private let repository: FacilityRepository
	@Binding private var selection: FacilityEntry.ID?
	private let busy: Bool
	private let setScanning: @MainActor (Bool) -> Void
	private let reset: (@MainActor () -> Void)?
	private let resetting: Bool
	private let editStructure: (@MainActor () -> Void)?
	private let editRegistry: (@MainActor () -> Void)?

	public init(
		client: BLEClient,
		repository: FacilityRepository,
		selection: Binding<FacilityEntry.ID?>,
		busy: Bool = false,
		setScanning: (@MainActor (Bool) -> Void)? = nil,
		reset: (@MainActor () -> Void)? = nil,
		resetting: Bool = false,
		editStructure: (@MainActor () -> Void)? = nil,
		editRegistry: (@MainActor () -> Void)? = nil
	) {
		self.client = client
		self.repository = repository
		_selection = selection
		self.busy = busy
		self.setScanning = setScanning ?? { repository.setScanning($0) }
		self.reset = reset
		self.resetting = resetting
		self.editStructure = editStructure
		self.editRegistry = editRegistry
	}

	public var body: some View {
		VStack(spacing: 0) {
			scanner
				.padding(.horizontal, 12)
				.padding(.vertical, 6)
			Divider()
			facilityList
		}
	}

	@ViewBuilder
	private var facilityList: some View {
		#if os(watchOS)
		// The NavigationStack path, not a second List selection, drives Watch navigation.
		List { facilityRows }
		#else
		List(selection: $selection) { facilityRows }
		#endif
	}

	@ViewBuilder
	private var facilityRows: some View {
		status
		ForEach(repository.facilities) { entry in
			NavigationLink(value: entry.id) {
				row(entry)
			}
			.disabled(resetting || (busy && selection != entry.id))
		}
	}

	private var scanStatus: String {
		if client.radioState == .ready && !client.scanning {
			return IoTNomenclature.iotScanPaused.title
		}
		return client.radioState.presentedValue
	}

	private var scanner: some View {
		let action = repository.scanning ? IoTNomenclature.iotPauseScan : IoTNomenclature.iotScan
		return VStack(alignment: .leading, spacing: 6) {
			Text(resetting ? "Resetting scanner…" : scanStatus)
				.font(.caption)
				.foregroundStyle(.secondary)
				.lineLimit(nil)
				.fixedSize(horizontal: false, vertical: true)
				.frame(maxWidth: .infinity, alignment: .leading)
			HStack(spacing: 8) {
				Button {
					setScanning(!repository.scanning)
				} label: {
					Label<Text, Image>(action)
						.labelStyle(.iconOnly)
						.frame(minWidth: 32, minHeight: 32)
				}
				.accessibility(action)
				#if os(macOS)
				.help(action.title)
				#endif
				#if os(watchOS)
				.disabled(busy || resetting)
				#else
				.disabled(resetting)
				#endif
				if let reset {
					let resetAction = IoTNomenclature.iotResetScan
					Button(action: reset) {
						Label<Text, Image>(resetAction)
							.labelStyle(.iconOnly)
							.frame(minWidth: 32, minHeight: 32)
					}
					.accessibility(resetAction)
					#if os(macOS)
					.help(resetAction.summary ?? resetAction.title)
					#endif
					.disabled(resetting)
				}
				if let editStructure {
					Button(action: editStructure) {
						Label("Structure editor", systemImage: "list.bullet.indent")
							.labelStyle(.iconOnly)
							.frame(minWidth: 32, minHeight: 32)
					}
					#if os(macOS)
					.help("Edit the live object graph")
					#endif
					.disabled(resetting)
				}
				if let editRegistry {
					Button(action: editRegistry) {
						Label("Facility Registry", systemImage: "list.bullet.rectangle.portrait")
							.labelStyle(.iconOnly)
							.frame(minWidth: 32, minHeight: 32)
					}
					#if os(macOS)
					.help("Facility Registry")
					#endif
					.disabled(resetting)
				}
				Spacer(minLength: 0)
			}
		}
	}

	@ViewBuilder
	private var status: some View {
		let reports = Dictionary(grouping: repository.currentRFIDObservations) { $0.sample.rfid.id }
		if !reports.isEmpty {
			Section("Current RFID") {
				ForEach(reports.keys.sorted { $0.lexicographicallyPrecedes($1) }, id: \.self) { tag in
					let record = repository.registry?.record(tag: tag)
					let locations = Set((reports[tag] ?? []).map {
						"\($0.location) · Reader \($0.sample.rfid.reader)"
					})
					VStack(alignment: .leading, spacing: 2) {
						Text(record.map { repository.displayName(for: $0) } ?? tag.sbjHexFormat())
						ForEach(locations.sorted(), id: \.self) { location in
							Text(location).font(.caption).foregroundStyle(.secondary)
						}
					}
				}
			}
		}
		if repository.facilities.isEmpty && client.radioState == .scanning {
			Text("Looking for supported devices…")
				.font(.callout)
				.foregroundStyle(.secondary)
		}
	}

	private func row(_ entry: FacilityEntry) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack {
				FacilityRegistryIcon(record: entry.registration, fallback: entry.facility.icon)
					.frame(width: 32, height: 32)
					.accessibilityHidden(true)
				Text(entry.name)
			}
			if let peripheral = entry.facility.bleDevice {
				Text(peripheral.service.name).font(.caption).foregroundStyle(.secondary)
			}
			let state = selection == entry.id || entry.isActive && !entry.connectionState.isDisconnected
				? entry.connectionState.presentedValue : IoTNomenclature.iotConnect.title
			Text("\(state) · \(entry.id.device.uuidString.prefix(6))")
				.font(.caption)
				.foregroundStyle(.secondary)
		}
	}
}
