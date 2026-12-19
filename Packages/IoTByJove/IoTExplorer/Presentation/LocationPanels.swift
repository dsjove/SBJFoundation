import Foundation
import SwiftUI
import IoTByJove
import IoTFacilities
import SBJLocalization

@MainActor
struct StationPanel: View {
	let station: RFIDStation
	let catalog: SampleCatalog
	let monitor: (() -> Void)?
	@State private var message = ""

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			Label("RFID reader", systemImage: "antenna.radiowaves.left.and.right")
				.font(.headline)
			if let monitor { Button("Keep listening and browse", action: monitor) }
			if let sample = station.reader?.currentRFID {
				Text("Reader \(sample.rfid.reader) · Pass \(sample.count)")
				Text(verbatim: sample.rfid.id.sbjHexFormat()).font(.caption.monospaced())
				Text(sample.date, style: .time)
				if let paired = catalog.locations.assignments.first(where: { $0.value == sample.rfid.id }) {
					Text("Assigned to \(catalog.locations.names[paired.key] ?? "Cube") · \(paired.key.uuidString.prefix(6))")
				} else {
					Text("Choose a discovered Cube to identify it by this tag.")
					ForEach(catalog.repository.facilities) { entry in
						if let cube = entry.value as? CubeFacility, cube.tag == nil {
							Button("Assign to \(cube.name) · \(cube.id.uuidString.prefix(6))") {
								guard station.reader?.currentRFID?.rfid.id == sample.rfid.id, !entry.isRemoved else { return }
								do {
									try catalog.locations.assign(tag: sample.rfid.id, to: cube.id, name: cube.name)
									catalog.locations.record(sample, station: station.id, location: station.location)
									catalog.saveTags()
									message = ""
								} catch { message = "Tag or Cube already assigned." }
							}
						}
					}
				}
			} else {
				Text("Waiting for a tag…").foregroundStyle(.secondary)
			}
			if !message.isEmpty { Text(message) }
			ForEach(catalog.locations.assignments.keys.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
				Button("Forget \(catalog.locations.names[id] ?? "Cube") · \(id.uuidString.prefix(6))", role: .destructive) {
					catalog.locations.unassign(id)
					catalog.saveTags()
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}

}

@MainActor
struct CubeLocationPanel: View {
	let facility: CubeFacility
	let catalog: SampleCatalog

	var body: some View {
		if let tag = facility.tag {
			VStack(alignment: .leading, spacing: 6) {
				Text(LocationStatus.sightingNomenclature.title).font(.headline)
				Text(verbatim: tag.sbjHexFormat()).font(.caption.monospaced())
				if let sighting = facility.lastSeen {
					Text("\(sighting.location) · Reader \(sighting.sample.rfid.reader)")
					Text(sighting.sample.date.formatted())
				} else {
					Text("No sighting recorded.")
				}
				Button("Forget tag", role: .destructive) {
					catalog.locations.unassign(facility.id)
					catalog.saveTags()
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		} else {
			Text("Assign a tag using an RFID reader to see the device’s last known location.")
				.font(.caption).foregroundStyle(.secondary)
		}
	}
}
