import Foundation
import SwiftUI
import IoTByJove
import SBJLocalization

@MainActor
public struct RFIDLocationView: View {
	private let deviceID: UUID
	private let locations: RFIDLocations
	private let didChange: () -> Void

	public init(
		deviceID: UUID,
		locations: RFIDLocations,
		didChange: @escaping () -> Void
	) {
		self.deviceID = deviceID
		self.locations = locations
		self.didChange = didChange
	}

	public var body: some View {
		if let tag = locations.assignments[deviceID] {
			VStack(alignment: .leading, spacing: 6) {
				Text(LocationStatus.sightingNomenclature.title).font(.headline)
				Text(verbatim: tag.sbjHexFormat()).font(.caption.monospaced())
				if let sighting = locations.lastSeen(deviceID) {
					Text("\(sighting.location) · Reader \(sighting.sample.rfid.reader)")
					Text(sighting.sample.date.formatted())
				} else {
					Text("No sighting recorded.")
				}
				Button("Forget tag", role: .destructive) {
					locations.unassign(deviceID)
					didChange()
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		} else {
			Text("Assign a tag using an RFID reader to see the device’s last known location.")
				.font(.caption).foregroundStyle(.secondary)
		}
	}
}
