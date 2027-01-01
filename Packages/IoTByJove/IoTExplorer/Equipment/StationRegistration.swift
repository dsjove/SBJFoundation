import Foundation
import SwiftUI
import IoTByJove
import IoTFacilities
import IoTVendors

extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	/// One installed Arduino station, with a single logical facility by default.
	static func explorerStation(storage: ExplorerStorage) -> Self {
		.init(BLEServiceIdentity(
			baseAddress: DeviceAddress(),
			// Fixed namespace of the deployed docking-station firmware.
			identifier: Data([0x54, 0x72, 0x61, 0x69, 0x6E, 0x20, 0x53, 0x74, 0x61, 0x74, 0x69, 0x6F]),
			name: "Docking Station"
		)) { device in
			let session = StationComponents.session(device: device, storage: storage, station: .init(facility: device.id, sourceDevice: device.id))
			session.facility(icon: .arduino, report: { .init(reader: $0.rfid.observations, device: device) })
				.presentedComponents { components, context in
					VStack(alignment: .leading, spacing: 6) {
						StationRFIDLabel(storage: storage, context: context, reader: components.rfid.observations)
						StationRegistryStatusView(storage: storage, context: context, registration: components.registration)
						ArduinoRFIDTimeoutControls(reader: components.rfid, context: context)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					ArduinoMatrixControls(display: components.matrix, context: context)
					DockingStatusView(docking: components.docking)
				}
		}
	}
}

/// Render only the current reader feedback; absence means unknown.
@MainActor
private struct StationRFIDLabel: View {
	let storage: ExplorerStorage
	let context: FacilityViewContext
	let reader: BLERFIDProducer
	@State private var registrationDraft: FacilityRegistryRecord?

	var body: some View {
		let sample = context.entry.connectionState == .connected ? reader.currentRFID : nil
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			Label("RFID", systemImage: "antenna.radiowaves.left.and.right")
				.font(.headline)
			Spacer(minLength: 0)
			if let sample {
				let uid = sample.rfid.id.map { String(format: "%02X", $0) }.joined(separator: " ")
				if let record = storage.registry.record(tag: sample.rfid.id) {
					let name = context.repository.displayName(for: record)
					Text(name == uid ? "Registered RFID" : name)
				} else {
					Text("Unregistered RFID")
					#if !os(watchOS)
					if storage.canEdit {
						Button("Register…") {
							guard context.entry.connectionState == .connected,
								reader.currentRFID?.rfid.id == sample.rfid.id,
								storage.registry.record(tag: sample.rfid.id) == nil else { return }
							registrationDraft = .init(identity: .rfid(sample.rfid.id))
						}
					}
					#endif
				}
				Text("\(uid) · Reader \(sample.rfid.reader)")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			} else {
				Text("Unknown").foregroundStyle(.secondary)
			}
		}
		.multilineTextAlignment(.trailing)
		.frame(maxWidth: .infinity, alignment: .leading)
		#if !os(watchOS)
		.sheet(item: $registrationDraft) { draft in
			FacilityRegistrationEditor(record: draft, registry: storage.registry,
				repository: context.repository, canEdit: storage.canEdit)
		}
		#endif
	}
}

/// Application policy, not a second transport protocol.
@MainActor
private struct StationRegistryStatusView: View {
	let storage: ExplorerStorage
	let context: FacilityViewContext
	let registration: ArduinoRFIDRegistry
	@State private var confirming = false

	private var station: FacilityRegistryBinding { .init(facility: context.entry.id.facility, sourceDevice: context.entry.id.device) }

	private func summary(tagCount: Int, publishedCount: Int?, authorized: Bool) -> String {
		guard authorized else { return "Registry: \(tagCount) tags · Not publishing" }
		guard publishedCount != nil else {
			return storage.error == nil ? "Registry: Waiting for document save" : "Registry: Cannot publish installation"
		}
		if registration.status == .saved, let count = registration.confirmedTagCount {
			return count == tagCount ? "Registry: \(count) tags saved" : "Registry: \(count) saved / \(tagCount) registered"
		}
		return registration.status.text
	}

	@ViewBuilder
	private func actions(authorized: Bool, canPublish: Bool) -> some View {
		if authorized {
			if canPublish {
				Button("Republish") {
					guard context.canWrite(ArduinoRFIDRegistryProtocol.command),
						!storage.saving, storage.error == nil else { return }
					registration.retry()
				}
				.disabled(!context.canWrite(ArduinoRFIDRegistryProtocol.command) || storage.saving ||
					storage.error != nil || registration.status == .synchronizing)
				.help("Republish registry to station")
			}
			Button("Stop publishing") { storage.authorizeStation(context.entry.id, enabled: false) }
		} else if storage.canEdit {
			Button("Publish…") { confirming = true }
				.help("Publish registry to station")
		}
	}

	var body: some View {
		let tagCount = storage.registry.records.filter { $0.rfid != nil }.count
		let authorized = storage.stationAuthorized(station)
		let table = storage.stationRegistrations(for: station)
		let title = summary(tagCount: tagCount, publishedCount: table?.entries.count, authorized: authorized)
		VStack(alignment: .leading, spacing: 3) {
			ViewThatFits(in: .horizontal) {
				HStack(spacing: 6) {
					Text(title).fixedSize(horizontal: true, vertical: false)
					Spacer(minLength: 0)
					actions(authorized: authorized, canPublish: table != nil)
				}
				VStack(alignment: .leading, spacing: 3) {
					Text(title)
					HStack(spacing: 6) {
						actions(authorized: authorized, canPublish: table != nil)
					}
				}
			}
			.font(.subheadline)
			if let error = storage.error {
				Text(error).font(.caption).foregroundStyle(.secondary)
			}
			if authorized, table != nil, let detail = registration.detail {
				Text(detail).font(.caption).foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.confirmationDialog("Replace this station’s RFID table?", isPresented: $confirming, titleVisibility: .visible) {
			Button("Publish registry") { storage.authorizeStation(context.entry.id, enabled: true) }
		} message: {
			Text("The saved installation document becomes the source of the station’s RFID table and its own idle image in onboard memory. An empty RFID table removes the tag registrations. The station continues to operate after disconnecting.")
		}
	}
}
