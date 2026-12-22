import Foundation
import IoTByJove
import IoTFacilities

/// Explorer persistence is independent of discovery and view selection.
@MainActor
final class ExplorerStorage {
	let locations = RFIDLocations()

	private struct BindingRecord: Codable {
		let device: UUID
		let name: String?
		let tag: Data
		let seen: RFIDLocations.Sighting?
	}
	private static let key = "Explorer.CubeRFID.v1"
	private static let labelKey = "Explorer.ReportedNames.v1"

	func saveReportedName(_ name: String?, device: UUID) {
		var labels = UserDefaults.standard.dictionary(forKey: Self.labelKey) as? [String: String] ?? [:]
		labels[device.uuidString] = DeviceNames.usable(name)
		UserDefaults.standard.set(labels, forKey: Self.labelKey)
	}

	func saveTags() {
		let bindings = locations.assignments.map { device, tag in
			BindingRecord(device: device, name: locations.names[device], tag: tag, seen: locations.lastSeen(device))
		}
		if let data = try? JSONEncoder().encode(bindings) { UserDefaults.standard.set(data, forKey: Self.key) }
	}

	init() {
		let registry = locations
		if let data = UserDefaults.standard.data(forKey: Self.key),
			let records = try? JSONDecoder().decode([BindingRecord].self, from: data) {
			for record in records {
				do {
					try registry.assign(tag: record.tag, to: record.device, name: record.name)
					if let seen = record.seen, seen.sample.rfid.id == record.tag {
						registry.record(seen.sample, station: seen.station, location: seen.location)
					}
				} catch { continue }
			}
		}
	}

	func restoreName(_ device: BLEDevice) {
		let labels = UserDefaults.standard.dictionary(forKey: Self.labelKey) as? [String: String] ?? [:]
		device.names.reported = labels[device.id.uuidString]
	}
}
